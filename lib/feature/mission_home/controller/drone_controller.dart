// your DroneController code exactly as given
// ---------------------------------------------------------------------------
// paste this whole block as-is in `drone_controller.dart`
// ---------------------------------------------------------------------------

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:vayu_rakshak/model/waypoint.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

// Top-level waypoint model (UI/JS-like)
class MissionWp {
  final double lat, lon;     // deg
  final double altM;         // meters AGL (up)
  final double speedMps;     // advisory
  MissionWp({required this.lat, required this.lon, required this.altM, required this.speedMps});
  Map<String, dynamic> toJson() => {'lat': lat, 'lon': lon, 'alt_m': altM, 'speed_mps': speedMps};
  static MissionWp fromJson(Map<String, dynamic> j) => MissionWp(
    lat: (j['lat'] as num).toDouble(),
    lon: (j['lon'] as num).toDouble(),
    altM: (j['alt_m'] as num).toDouble(),
    speedMps: (j['speed_mps'] as num).toDouble(),
  );
}

// Top-level internal NED target
class _NedTarget {
  final double xN, yE, zD, speedMps;
  _NedTarget(this.xN, this.yE, this.zD, this.speedMps);
}

// Position history point for 3D visualization
class DronePoint {
  final double x, y, z;
  final DateTime timestamp;
  DronePoint(this.x, this.y, this.z, this.timestamp);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is DronePoint &&
              runtimeType == other.runtimeType &&
              x == other.x &&
              y == other.y &&
              z == other.z;

  @override
  int get hashCode => x.hashCode ^ y.hashCode ^ z.hashCode;
}

class DroneController extends GetxController {
  final rosUrl = 'ws://192.168.1.2:9090'.obs;

  // Connection status
  final isRosConnected = false.obs;
  final isPx4Connected = false.obs;

  // Flight state
  final flightMode = 'UNKNOWN'.obs;
  final isArmed = false.obs;
  final missionStatus = 'IDLE'.obs;

  // Auto sequence status
  final autoSequenceStatus = 'IDLE'.obs;

  static const Map<int, String> _navToMode = {
    0: 'MANUAL', 1: 'ALTCTL', 2: 'POSCTL', 3: 'AUTO.MISSION',
    4: 'HOLD', 5: 'RTL', 6: 'ACRO', 7: 'OFFBOARD', 8: 'STABILIZED',
    9: 'RATTITUDE', 10: 'TAKEOFF', 11: 'LAND', 12: 'FOLLOW',
    13: 'PRECLAND', 14: 'ORBIT',
  };

  // Battery
  final batteryPercent = 0.0.obs;
  final batteryVoltage = 0.0.obs;
  final batteryCurrent = 0.0.obs;
  final batteryTemp = 0.0.obs;
  final batteryConnected = false.obs;

  // Local position (NED)
  final posX = 0.0.obs;
  final posY = 0.0.obs;
  final posZ = 0.0.obs;

  // Speed
  final speedMps = 0.0.obs;
  final speedKmh = 0.0.obs;

  // Global position
  final gpsLat = 0.0.obs;
  final gpsLon = 0.0.obs;
  final gpsAlt = 0.0.obs;
  final gpsSats = 0.obs;
  final gpsFixType = 0.obs;

  // Attitude (deg)
  final roll = 0.0.obs;
  final pitch = 0.0.obs;
  final yaw = 0.0.obs;
  final heading = 0.0.obs;

  // Arming errors
  final armErrors = <String>[].obs;

  // Position history for 3D visualization
  final RxList<DronePoint> positionHistory = <DronePoint>[].obs;

  // Internals
  WebSocketChannel? _ch;
  StreamSubscription? _sub;

  // Heartbeat for PX4 link
  DateTime _lastPx4Heartbeat = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _px4StaleTimer;

  // Offboard loop
  Timer? _offboardTimer;
  int _warmupCycles = 0;

  // PX4 custom main modes
  static const int _PX4_MAIN_MANUAL = 1;
  static const int _PX4_MAIN_ALTCTL = 2;
  static const int _PX4_MAIN_POSCTL = 3;
  static const int _PX4_MAIN_AUTO   = 4;
  static const int _PX4_MAIN_ACRO   = 5;
  static const int _PX4_MAIN_OFFB   = 6;
  static const int _PX4_MAIN_STAB   = 7;
  static const int _PX4_MAIN_RATT   = 8;

  // PX4 AUTO submodes
  static const int _PX4_AUTO_READY      = 1;
  static const int _PX4_AUTO_TAKEOFF    = 2;
  static const int _PX4_AUTO_LOITER     = 3;
  static const int _PX4_AUTO_MISSION    = 4;
  static const int _PX4_AUTO_RTL        = 5;
  static const int _PX4_AUTO_LAND       = 6;
  static const int _PX4_AUTO_RTGS       = 7;
  static const int _PX4_AUTO_FOLLOW     = 8;
  static const int _PX4_AUTO_PRECLAND   = 9;

  List<double> _vec3(num x, num y, num z) => [x.toDouble(), y.toDouble(), z.toDouble()];
  List<double> _zero3 = [0.0, 0.0, 0.0];

  // Origin for NED conversion
  double? _originLatDeg, _originLonDeg, _originAltM;
  bool _xyGlobal = false;

  // Home position for mission upload
  double? _homeLat, _homeLon;
  bool _homePositionSet = false;
  static const double _FALLBACK_LAT = 47.3977;
  static const double _FALLBACK_LON = 8.5456;

  // Mission runtime state
  final RxList<MissionWp> missionWps = <MissionWp>[].obs;
  List<_NedTarget> _mission = [];
  int _missionIdx = 0;
  Timer? _missionTimer;
  bool _missionActive = false;
  bool _missionPaused = false;

  @override
  void onInit() {
    super.onInit();
    _px4StaleTimer = Timer.periodic(const Duration(seconds: 1), (_) => _recomputePx4());
  }

  @override
  void onClose() {
    disconnect();
    _px4StaleTimer?.cancel();
    _missionTimer?.cancel();
    _offboardTimer?.cancel();
    super.onClose();
  }

  // Connection ---------------------------------------------------------------
  void connect() {
    if (_ch != null) {
      _log('CONNECT: already connected');
      return;
    }
    _log('CONNECT -> ${rosUrl.value}');
    try {
      _ch = WebSocketChannel.connect(Uri.parse(rosUrl.value));
      isRosConnected.value = true;

      _sub = _ch!.stream.listen(_onMessage,
          onDone: () { _log('SOCKET DONE'); _handleClose(); },
          onError: (e, st) { _log('SOCKET ERROR: $e'); _handleClose(); });

      _subscribe('/droneconnected', 'std_msgs/msg/Bool');
      _subscribe('/droneflightmode', 'std_msgs/msg/String');
      _subscribe('/dronearmed', 'std_msgs/msg/Bool');
      _subscribe('/dronestatus', 'std_msgs/msg/String');
      _subscribe('/drone/arm_errors', 'std_msgs/msg/String');

      _subscribe('/fmu/out/vehicle_status', 'px4_msgs/msg/VehicleStatus');
      _subscribe('/fmu/out/vehicle_local_position', 'px4_msgs/msg/VehicleLocalPosition');
      _subscribe('/fmu/out/vehicle_global_position', 'px4_msgs/msg/VehicleGlobalPosition');
      _subscribe('/fmu/out/vehicle_attitude', 'px4_msgs/msg/VehicleAttitude');
      _subscribe('/fmu/out/battery_status', 'px4_msgs/msg/BatteryStatus');
      _subscribe('/fmu/out/vehicle_gps_position', 'px4_msgs/msg/SensorGps');

      _log('SUBSCRIPTIONS SENT');
    } catch (e) {
      _log('CONNECT EXCEPTION: $e');
      _handleClose();
    }
  }

  void disconnect() {
    _log('DISCONNECT -> closing socket');
    _ch?.sink.close();
    _handleClose();
  }

  void _handleClose() {
    _offboardTimer?.cancel();
    _missionTimer?.cancel();
    _sub?.cancel();
    _sub = null;
    _ch = null;
    isRosConnected.value = false;
    isPx4Connected.value = false;
  }

  // rosbridge helpers --------------------------------------------------------
  void _subscribe(String topic, String type) {
    final payload = {'op': 'subscribe', 'topic': topic, 'type': type, 'queue_length': 10};
    _log('SUB -> $payload');
    _send(payload);
  }

  void _publish(String topic, Map<String, dynamic> msg) {
    if (_ch == null) return;
    final payload = {'op': 'publish', 'topic': topic, 'msg': msg};
    final safe = _sanitizeForJson(payload);
    _log('TX -> $topic :: ${msg.keys.toList()}');
    _ch!.sink.add(jsonEncode(safe));
  }

  dynamic _sanitizeForJson(dynamic v) {
    if (v is num) return v.isFinite ? v : 0.0;
    if (v is List) return v.map(_sanitizeForJson).toList();
    if (v is Map) {
      return v.map((k, val) => MapEntry(k, _sanitizeForJson(val)));
    }
    return v;
  }

  void _send(Map<String, dynamic> m) {
    try { _ch?.sink.add(jsonEncode(m)); } catch (e) { _log('SEND ERROR: $e'); }
  }

  // parsing utils ------------------------------------------------------------
  num _asNum(dynamic v, [num fb = 0]) {
    if (v is num) return v;
    if (v is String) return num.tryParse(v) ?? fb;
    return fb;
  }

  Map<String, double> _quatToEuler(num w, num x, num y, num z) {
    final sinr_cosp = 2.0 * (w * x + y * z);
    final cosr_cosp = 1.0 - 2.0 * (x * x + y * y);
    final rollRad = atan2(sinr_cosp, cosr_cosp);
    final sinp = 2.0 * (w * y - z * x);
    final pitchRad = sinp.abs() >= 1 ? (sinp.sign * pi / 2) : asin(sinp);
    final siny_cosp = 2.0 * (w * z + x * y);
    final cosy_cosp = 1.0 - 2.0 * (y * y + z * z);
    final yawRad = atan2(siny_cosp, cosy_cosp);
    return {
      'roll': rollRad * 180.0 / pi,
      'pitch': pitchRad * 180.0 / pi,
      'yaw': yawRad * 180.0 / pi,
      'heading': ((yawRad * 180.0 / pi) + 360.0) % 360.0
    };
  }

  // heartbeat / PX4 connected -----------------------------------------------
  void _markHeartbeat() { _lastPx4Heartbeat = DateTime.now(); _recomputePx4(); }

  void _recomputePx4() {
    final recent = DateTime.now().difference(_lastPx4Heartbeat) < const Duration(seconds: 2);
    final connected = batteryConnected.value || recent;
    if (isPx4Connected.value != connected) {
      isPx4Connected.value = connected;
      _log('PX4 CONNECT=${isPx4Connected.value} (battery=${batteryConnected.value}, recent=$recent)');
    }
  }

  // message handler ----------------------------------------------------------
  void _onMessage(dynamic ev) {
    final s = ev is String ? ev : ev.toString();
    Map<String, dynamic>? data;
    try { data = jsonDecode(s) as Map<String, dynamic>; } catch (_) { _log('RX non-JSON'); return; }
    if (data['op'] != 'publish') return;

    final topic = data['topic'] as String? ?? '';
    final msg = data['msg'] as Map<String, dynamic>?; if (msg == null) return;

    switch (topic) {
      case '/droneconnected':
      case 'droneconnected':
        final val = (msg['data'] == true);
        if (val) _lastPx4Heartbeat = DateTime.now();
        isPx4Connected.value = val || isPx4Connected.value;
        break;

      case '/droneflightmode':
      case 'droneflightmode':
        flightMode.value = msg['data'] as String? ?? 'UNKNOWN';
        break;

      case '/dronearmed':
      case 'dronearmed':
        isArmed.value = (msg['data'] == true);
        break;

      case '/dronestatus':
      case 'dronestatus':
        final text = msg['data'] as String? ?? '';
        missionStatus.value = text;
        break;

      case '/drone/arm_errors':
      case 'drone/arm_errors':
        final t = (msg['data'] as String? ?? '').trim();
        armErrors.value = t.isEmpty || t.contains('No errors')
            ? <String>[]
            : t.split('|').where((e) => e.trim().isNotEmpty).toList();
        break;

      case '/fmu/out/vehicle_status': {
        final ns = _asNum(msg['nav_state']).toInt();
        flightMode.value = _navToMode[ns] ?? 'UNKNOWN';
        final arming = _asNum(msg['arming_state']).toInt();
        isArmed.value = (arming == 2);
        _markHeartbeat();
        break;
      }

      case '/fmu/out/vehicle_local_position': {
        final newX = _asNum(msg['x']).toDouble();
        final newY = _asNum(msg['y']).toDouble();
        final newZ = _asNum(msg['z']).toDouble();

        // Update position observables
        posX.value = newX;
        posY.value = newY;
        posZ.value = newZ;

        positionHistory.add(DronePoint(newX, newY, newZ, DateTime.now()));

        final vx = _asNum(msg['vx']).toDouble();
        final vy = _asNum(msg['vy']).toDouble();
        final v = sqrt(vx * vx + vy * vy);
        speedMps.value = v;
        speedKmh.value = v * 3.6;

        if (msg.containsKey('xy_global') && msg['xy_global'] == true) {
          _xyGlobal = true;
          final rl = msg['ref_lat']; final ro = msg['ref_lon']; final ra = msg['ref_alt'];
          if (rl is num) _originLatDeg = rl.toDouble();
          if (ro is num) _originLonDeg = ro.toDouble();
          if (ra is num) _originAltM = ra.toDouble();
        }
        _markHeartbeat();
        print("LOCAL POSITION: x=${posX.value}, y=${posY.value}, z=${posZ.value}");
        break;
      }

      case '/fmu/out/vehicle_global_position':
        gpsLat.value = _asNum(msg['lat']).toDouble();
        gpsLon.value = _asNum(msg['lon']).toDouble();
        gpsAlt.value = _asNum(msg['alt']).toDouble();

        if (!_homePositionSet && gpsLat.value != 0.0 && gpsLon.value != 0.0) {
          _homeLat = gpsLat.value;
          _homeLon = gpsLon.value;
          _homePositionSet = true;
          _log('HOME SET: lat=${_homeLat}, lon=${_homeLon}');
        }
        _markHeartbeat();
        break;

      case '/fmu/out/vehicle_attitude': {
        final q = msg['q'];
        if (q is List && q.length == 4) {
          final e = _quatToEuler(q[0] as num, q[1] as num, q[2] as num, q[3] as num);
          roll.value = e['roll']!;
          pitch.value = e['pitch']!;
          yaw.value = e['yaw']!;
          heading.value = e['heading']!;
        }
        _markHeartbeat();
        break;
      }

      case '/fmu/out/battery_status': {
        batteryVoltage.value = _asNum(msg['voltage_v']).toDouble();
        batteryCurrent.value = _asNum(msg['current_a']).toDouble();
        final rem = _asNum(msg['remaining']).toDouble();
        batteryPercent.value = (rem.isNaN ? 0.0 : rem.clamp(0, 1) * 100.0);
        batteryTemp.value = _asNum(msg['temperature']).toDouble();
        batteryConnected.value = (msg['connected'] == true);
        if (batteryVoltage.value <= 0 && msg['voltage_cell_v'] is List && (msg['voltage_cell_v'] as List).isNotEmpty) {
          final firstCell = (msg['voltage_cell_v'] as List).first;
          if (firstCell is num) batteryVoltage.value = firstCell.toDouble();
        }
        _markHeartbeat();
        break;
      }

      case '/fmu/out/vehicle_gps_position':
        gpsSats.value = _asNum(msg['satellites_used']).toInt();
        gpsFixType.value = _asNum(msg['fix_type']).toInt();
        _markHeartbeat();
        break;
    }
  }

  // Position History Management ----------------------------------------------
  void clearPositionHistory() {
    positionHistory.clear();
    _log('Position history cleared');
  }

  List<DronePoint> getHistoryInRange(Duration duration) {
    final cutoff = DateTime.now().subtract(duration);
    return positionHistory.where((p) => p.timestamp.isAfter(cutoff)).toList();
  }

  // Offboard basics ----------------------------------------------------------
  int _nowMicros() => DateTime.now().microsecondsSinceEpoch;

  void publishOffboardControlModePosition() {
    _publish('/fmu/in/offboard_control_mode', {
      'timestamp': _nowMicros(),
      'position': true,
      'velocity': false,
      'acceleration': false,
      'attitude': false,
      'body_rate': false,
      'thrust_and_torque': false,
      'direct_actuator': false,
    });
  }

  void vehicleCommand(int command, {double p1 = 0, double p2 = 0, double p3 = 0}) {
    _publish('/fmu/in/vehicle_command', {
      'timestamp': _nowMicros(),
      'param1': p1, 'param2': p2, 'param3': p3, 'param4': 0.0,
      'param5': 0.0, 'param6': 0.0, 'param7': 0.0,
      'command': command, 'target_system': 1, 'target_component': 1,
      'source_system': 1, 'source_component': 1, 'from_external': true
    });
  }

  void setOffboardMode() { vehicleCommand(176, p1: 1.0, p2: 6.0); _log('CMD: Set OFFBOARD'); }
  void armVehicle() { vehicleCommand(400, p1: 1.0); _log('CMD: ARM'); }
  void disarmVehicle() { vehicleCommand(400, p1: 0.0); _log('CMD: DISARM'); }

  void offboardTakeoff({double altM = 5.0, int hz = 10}) {
    _offboardTimer?.cancel();
    final period = Duration(milliseconds: (1000 ~/ hz));
    int ticks = 0;
    final zDown = -altM;

    _offboardTimer = Timer.periodic(period, (_) {
      publishOffboardControlModePosition();
      _publish('/fmu/in/trajectory_setpoint', {
        'timestamp': _nowMicros(),
        'position': _vec3(posX.value, posY.value, zDown),
        'velocity': _zero3,
        'acceleration': _zero3,
        'jerk': _zero3,
        'yaw': 0.0,
        'yawspeed': 0.0,
      });

      if (ticks == hz) setOffboardMode();
      if (ticks == hz + 1) armVehicle();
      ticks++;
    });
    _log('Offboard takeoff: target=${altM}m streaming ${hz}Hz');
  }

  // AUTO TAKEOFF + MISSION START (Combined) ----------------------------
  void autoTakeoffAndStartMission({
    double takeoffAltM = 5.0,
    bool isLocalMission = true,
    int hz = 10,
  }) {
    if (!isRosConnected.value) {
      _log('⚠️ Not connected to ROS');
      autoSequenceStatus.value = 'ERROR: Not connected';
      return;
    }

    if (missionWps.isEmpty) {
      _log('⚠️ No waypoints uploaded');
      autoSequenceStatus.value = 'ERROR: No waypoints';
      return;
    }

    _log('🚀 AUTO SEQUENCE: Offboard → Arm → Takeoff ${takeoffAltM}m → Start Mission');
    autoSequenceStatus.value = '0/4 Initializing...';

    _offboardTimer?.cancel();
    final period = Duration(milliseconds: (1000 ~/ hz));
    int ticks = 0;
    final zDown = -takeoffAltM;
    bool tookOff = false;

    _offboardTimer = Timer.periodic(period, (_) {
      publishOffboardControlModePosition();

      _publish('/fmu/in/trajectory_setpoint', {
        'timestamp': _nowMicros(),
        'position': _vec3(posX.value, posY.value, zDown),
        'velocity': _zero3,
        'acceleration': _zero3,
        'jerk': _zero3,
        'yaw': 0.0,
        'yawspeed': 0.0,
      });

      if (ticks == hz) {
        setOffboardMode();
        autoSequenceStatus.value = '1/4 Offboard Mode Set';
        _log('✅ Offboard mode set');
      }

      if (ticks == hz + 1) {
        armVehicle();
        autoSequenceStatus.value = '2/4 Armed';
        _log('✅ Armed');
      }

      if (ticks > hz + 2 && !tookOff) {
        final currentAltitude = -posZ.value;
        final targetAltitude = takeoffAltM;

        autoSequenceStatus.value = '3/4 Climbing (${currentAltitude.toStringAsFixed(1)}m/${targetAltitude.toStringAsFixed(1)}m)';

        if ((currentAltitude - targetAltitude).abs() < 0.5) {
          _log('✅ Reached ${takeoffAltM}m altitude');
          autoSequenceStatus.value = '3/4 Stabilizing at ${takeoffAltM}m...';
          tookOff = true;

          Future.delayed(const Duration(seconds: 2), () {
            _offboardTimer?.cancel();

            autoSequenceStatus.value = '4/4 Starting Mission...';

            if (isLocalMission) {
              startLocalWaypointMission();
            } else {
              startGPSGlobalMission();
            }

            Future.delayed(const Duration(seconds: 3), () {
              autoSequenceStatus.value = 'IDLE';
            });
          });
        }
      }

      ticks++;
    });
  }

  // Flight Mode via DO_SET_MODE (PX4 custom main/sub) ------------------------
  void setFlightModeMain(int main, {int sub = 0}) {
    vehicleCommand(176, p1: 1.0, p2: main.toDouble(), p3: sub.toDouble());
    _log('REQ MODE main=$main sub=$sub');
  }

  void setModeManual()     => setFlightModeMain(_PX4_MAIN_MANUAL);
  void setModeAltCtl()     => setFlightModeMain(_PX4_MAIN_ALTCTL);
  void setModePosCtl()     => setFlightModeMain(_PX4_MAIN_POSCTL);
  void setModeStabilized() => setFlightModeMain(_PX4_MAIN_STAB);
  void setModeAcro()       => setFlightModeMain(_PX4_MAIN_ACRO);
  void setModeRattitude()  => setFlightModeMain(_PX4_MAIN_RATT);
  void setModeOffboard()   => setFlightModeMain(_PX4_MAIN_OFFB);
  void setModeHold()       => setFlightModeMain(_PX4_MAIN_AUTO, sub: _PX4_AUTO_LOITER);
  void setModeMission()    => setFlightModeMain(_PX4_MAIN_AUTO, sub: _PX4_AUTO_MISSION);
  void setModeRTL()        => setFlightModeMain(_PX4_MAIN_AUTO, sub: _PX4_AUTO_RTL);
  void setModeTakeoff()    => setFlightModeMain(_PX4_MAIN_AUTO, sub: _PX4_AUTO_TAKEOFF);
  void setModeLand()       => setFlightModeMain(_PX4_MAIN_AUTO, sub: _PX4_AUTO_LAND);

  // JS-STYLE MISSION UPLOAD (LOCAL NED) -------------------------------------
  void uploadLocalMission() {
    if (missionWps.isEmpty || !isRosConnected.value) {
      _log('⚠️ Cannot upload: no waypoints or not connected');
      return;
    }

    _log('📤 Uploading ${missionWps.length} local waypoints...');

    final homeLat = _homePositionSet ? _homeLat! : _FALLBACK_LAT;
    final homeLon = _homePositionSet ? _homeLon! : _FALLBACK_LON;

    for (final wp in missionWps) {
      final x = (wp.lat - homeLat) * 111320.0;
      final y = (wp.lon - homeLon) * 111320.0 * cos(homeLat * pi / 180.0);

      _publish('/mission/waypoint', {
        'data': [x, y, -wp.altM, wp.speedMps]
      });
    }

    _log('✅ Local waypoints uploaded');
  }

  // JS-STYLE MISSION UPLOAD (GPS GLOBAL) ------------------------------------
  void uploadGPSMission() {
    if (missionWps.isEmpty || !isRosConnected.value) {
      _log('⚠️ Cannot upload: no waypoints or not connected');
      return;
    }

    _log('📤 Uploading ${missionWps.length} GPS waypoints...');

    for (final wp in missionWps) {
      _publish('/mission/gps_waypoint', {
        'data': [wp.lat, wp.lon, wp.altM, wp.speedMps]
      });
    }

    _log('✅ GPS waypoints uploaded');
  }

  // JS-STYLE START LOCAL WAYPOINT MISSION -----------------------------------
  void startLocalWaypointMission() {
    if (!isRosConnected.value) {
      _log('⚠️ Not connected to ROS');
      return;
    }

    _log('📍 Starting WAYPOINT mission (local NED)');
    _publish('/mission/start', {'data': true});
  }

  // JS-STYLE START GPS MISSION ----------------------------------------------
  void startGPSGlobalMission() {
    if (!isRosConnected.value) {
      _log('⚠️ Not connected to ROS');
      return;
    }

    _log('🌍 Starting GPS_GLOBAL mission');
    _publish('/drone/cmd/mission_select', {'data': 'gps_global'});

    Future.delayed(const Duration(milliseconds: 100), () {
      _publish('/mission/start', {'data': true});
      _log('🚀 GPS mission started!');
    });
  }

  // Mission planner (add/remove/clear) ---------------------------------------
  void missionAddLatLon(double lat, double lon, {double altM = 5.0, double speedMps = 30.0}) {
    missionWps.add(MissionWp(lat: lat, lon: lon, altM: altM, speedMps: speedMps));
    _log('MISSION ADD lat=$lat lon=$lon alt=$altM speed=$speedMps');
  }

  void missionRemoveLast() {
    if (missionWps.isNotEmpty) {
      final wp = missionWps.removeLast();
      _log('MISSION REMOVE lat=${wp.lat} lon=${wp.lon}');
    }
  }

  void missionClear() {
    missionWps.clear();
    _log('MISSION CLEAR all');
  }

  void missionUploadFromLatLngList(
      List<Waypoint> latLngs, {
        double altM = 5.0,
        double speedMps = 30.0,
        bool append = false,
        bool dedupeConsecutive = true,
      }) {
    final alt = (altM.isFinite && altM > 0) ? altM : 5.0;
    final spd = (speedMps.isFinite && speedMps > 0) ? speedMps : 30.0;

    if (!append) missionWps.clear();

    Map<String, double>? last;
    int added = 0;

    for (final p in latLngs) {
      final lat = p.lat;
      final lon = p.lon;

      if (!lat.isFinite || !lon.isFinite) continue;
      if (lat < -90 || lat > 90) continue;
      if (lon < -180 || lon > 180) continue;

      if (dedupeConsecutive && last != null) {
        if (lat == last['lat'] && lon == last['lon']) continue;
      }

      final double wpAlt = (p.alt.isFinite && p.alt > 0) ? p.alt : alt;
      final double wpSpd = (p.speed.isFinite && p.speed > 0) ? p.speed : spd;

      missionWps.add(MissionWp(lat: lat, lon: lon, altM: wpAlt, speedMps: wpSpd));

      last = {'lat': lat, 'lon': lon};
      added++;
    }

    _log("MISSION UPLOAD from UI added=$added total=${missionWps.length}");
  }

  void missionPause() {
    _publish('/drone/cmd/mission_stop', {'data': true});
    _log('MISSION PAUSE');
  }

  void missionStop({bool disarm = false}) {
    _publish('/drone/cmd/mission_stop', {'data': true});
    _log('MISSION STOP');
    if (disarm) disarmVehicle();
  }

  void _log(String m) { debugPrint('[${DateTime.now().toIso8601String()}] $m'); }

  // Enable Offboard Mode via ROS Topic (Alternative Method)
  void enableOffboard() {
    if (!isRosConnected.value) {
      _log('⚠️ Cannot enable offboard: not connected');
      return;
    }

    _log('🛸 OFFBOARD mode requested via topic');

    _publish('/drone/cmd/offboard', {
      'data': true
    });
  }
}

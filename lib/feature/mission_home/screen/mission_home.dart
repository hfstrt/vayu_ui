import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:vayu_rakshak/utils/colors.dart';
import 'package:vayu_rakshak/utils/strings.dart';
import '../../trectory/altitude_direction_chart.dart';
import '../../trectory/drone_3d_trajectory.dart';
import '../../trectory/rviz.dart';
import '../controller/drone_controller.dart';
import '../controller/mission_controller.dart';
import 'drone_map_page.dart';

class MissionHome extends StatelessWidget {
  MissionHome({super.key});

  final c = Get.find<DroneController>();
  final m = Get.put(MissionController());

  // All local UI state stays in GetX
  final RxBool isExpanded = false.obs; // Show telemetry by default
  final RxString selectedFlightMode = ''.obs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text(appName),
            const SizedBox(width: 50),

            // Map Mode dropdown
            Obx(() {
              return Container(
                height: 35,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: darkRed.withOpacity(0.3)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<MapMode>(
                    value: m.mode.value,
                    icon: const Icon(Icons.arrow_drop_down),
                    items: const [
                      DropdownMenuItem(
                        value: MapMode.move,
                        child: Row(
                          children: [
                            Icon(Icons.map, size: 18, color: darkRed),
                            SizedBox(width: 8),
                            Text('Map View'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: MapMode.draw,
                        child: Row(
                          children: [
                            Icon(Icons.edit_location, size: 18, color: darkRed),
                            SizedBox(width: 8),
                            Text('Mission Plan'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: MapMode.rviz,
                        child: Row(
                          children: [
                            Icon(Icons.area_chart, size: 18, color: darkRed),
                            SizedBox(width: 8),
                            Text('RViz'),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) m.setMode(val);
                    },
                  ),
                ),
              );
            }),

            const SizedBox(width: 8),

            // Flight Mode dropdown
            Obx(() {
              return Container(
                height: 35,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: darkRed.withOpacity(0.3)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    hint: Row(
                      children: const [
                        Icon(Icons.flight_takeoff, size: 18),
                        SizedBox(width: 8),
                        Text('Flight Mode'),
                      ],
                    ),
                    value: selectedFlightMode.value.isEmpty
                        ? null
                        : selectedFlightMode.value,
                    icon: const Icon(Icons.arrow_drop_down),
                    items: const [
                      DropdownMenuItem(
                        value: 'MANUAL',
                        child: Text('🎮 Manual'),
                      ),
                      DropdownMenuItem(
                        value: 'ALTCTL',
                        child: Text('📏 AltCtl'),
                      ),
                      DropdownMenuItem(
                        value: 'POSCTL',
                        child: Text('📍 PosCtl'),
                      ),
                      DropdownMenuItem(
                        value: 'STABILIZED',
                        child: Text('⚖️ Stabilized'),
                      ),
                      DropdownMenuItem(value: 'ACRO', child: Text('🎯 Acro')),
                      DropdownMenuItem(
                        value: 'RATTITUDE',
                        child: Text('🔄 Rattitude'),
                      ),
                      DropdownMenuItem(
                        value: 'OFFBOARD',
                        child: Text('🖥️ Offboard'),
                      ),
                      DropdownMenuItem(value: 'HOLD', child: Text('⏸️ Hold')),
                      DropdownMenuItem(value: 'RTL', child: Text('🏠 RTL')),
                      DropdownMenuItem(
                        value: 'TAKEOFF',
                        child: Text('🛫 Takeoff'),
                      ),
                      DropdownMenuItem(value: 'LAND', child: Text('🛬 Land')),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      selectedFlightMode.value = val;
                      switch (val) {
                        case 'MANUAL':
                          c.setModeManual();
                          break;
                        case 'ALTCTL':
                          c.setModeAltCtl();
                          break;
                        case 'POSCTL':
                          c.setModePosCtl();
                          break;
                        case 'STABILIZED':
                          c.setModeStabilized();
                          break;
                        case 'ACRO':
                          c.setModeAcro();
                          break;
                        case 'RATTITUDE':
                          c.setModeRattitude();
                          break;
                        case 'OFFBOARD':
                          c.setModeOffboard();
                          break;
                        case 'HOLD':
                          c.setModeHold();
                          break;
                        case 'RTL':
                          c.setModeRTL();
                          break;
                        case 'TAKEOFF':
                          c.setModeTakeoff();
                          break;
                        case 'LAND':
                          c.setModeLand();
                          break;
                      }
                      Get.snackbar(
                        '✈️ Flight Mode',
                        'Switching to $val',
                        backgroundColor: darkRed,
                        colorText: Colors.white,
                        snackPosition: SnackPosition.BOTTOM,
                        duration: const Duration(seconds: 2),
                      );
                    },
                  ),
                ),
              );
            }),

            const SizedBox(width: 8),

            // Arm/Disarm button
            Obx(
              () => _button(
                c.isArmed.value ? "🔓 Disarm" : "🔒 Arm",
                onPressed: c.isArmed.value ? c.disarmVehicle : c.armVehicle,
                isActive: c.isArmed.value,
              ),
            ),

            const SizedBox(width: 8),

            // Toggle telemetry
            Obx(
              () => _button(
                isExpanded.value ? "Hide Status ▲" : "Show Status ▼",
                onPressed: isExpanded.toggle,
                isActive: isExpanded.value,
              ),
            ),
          ],
        ),
        centerTitle: false,
        actions: [
          // Connection status indicators
          Obx(
            () => Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _row('ROS', c.isRosConnected.value),
                _row('PX4', c.isPx4Connected.value),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Connect/Disconnect button
          Obx(
            () => ElevatedButton.icon(
              onPressed: c.isRosConnected.value ? c.disconnect : c.connect,
              style: ElevatedButton.styleFrom(
                backgroundColor: c.isRosConnected.value
                    ? Colors.green
                    : Colors.white,
              ),
              icon: Icon(
                c.isRosConnected.value ? Icons.link_off : Icons.link,
                color: c.isRosConnected.value ? Colors.white : darkRed,
              ),
              label: Text(
                c.isRosConnected.value ? 'Disconnect' : 'Connect',
                style: TextStyle(
                  color: c.isRosConnected.value ? Colors.white : darkRed,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Collapsible telemetry section
          Obx(
            () => AnimatedCrossFade(
              duration: const Duration(milliseconds: 300),
              crossFadeState: isExpanded.value
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: _buildTelemetryRow(),
              secondChild: const SizedBox.shrink(),
            ),
          ),

          // Map view
          Obx(
            () => m.mode.value == MapMode.rviz
                ? Expanded(child: RViz())
                : const Expanded(child: DroneMapPage()),
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryRow() {
    return Container(
      padding: const EdgeInsets.all(8.0),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Flight status
            _section('✈️ Flight', [
              _text('Mode', c.flightMode.value),
              _text('Armed', c.isArmed.value ? '🔓 YES' : '🔒 NO'),
              _text('Mission', c.missionStatus.value),
            ]),

            // Battery
            Obx(
              () => _section('🔋 Battery', [
                _text('Connected', c.batteryConnected.value ? '✅ YES' : '❌ NO'),
                _text(
                  'Percent',
                  '${c.batteryPercent.value.toStringAsFixed(1)}%',
                ),
                _text(
                  'Voltage',
                  '${c.batteryVoltage.value.toStringAsFixed(2)} V',
                ),
                _text(
                  'Current',
                  '${c.batteryCurrent.value.toStringAsFixed(2)} A',
                ),
                _text('Temp', '${c.batteryTemp.value.toStringAsFixed(1)} °C'),
              ]),
            ),

            // Position (NED)
            Obx(
              () => _section('📍 Position (NED)', [
                _text('X (North)', '${c.posX.value.toStringAsFixed(2)} m'),
                _text('Y (East)', '${c.posY.value.toStringAsFixed(2)} m'),
                _text('Z (Down)', '${c.posZ.value.toStringAsFixed(2)} m'),
              ]),
            ),

            // Speed
            Obx(
              () => _section('💨 Speed', [
                _text('Current', '${c.speedMps.value.toStringAsFixed(1)} m/s'),
                _text(
                  'Current (km/h)',
                  '${c.speedKmh.value.toStringAsFixed(1)} km/h',
                ),
              ]),
            ),

            // GPS
            Obx(
              () => _section('🛰️ GPS', [
                _text('Lat', c.gpsLat.value.toStringAsFixed(7)),
                _text('Lon', c.gpsLon.value.toStringAsFixed(7)),
                _text('Alt', '${c.gpsAlt.value.toStringAsFixed(2)} m'),
                _text('Sats', '${c.gpsSats.value} 📡'),
                _text('Fix', _gpsFixType(c.gpsFixType.value)),
              ]),
            ),

            // Attitude
            Obx(
              () => _section('🎯 Attitude', [
                _text('Roll', '${c.roll.value.toStringAsFixed(1)}°'),
                _text('Pitch', '${c.pitch.value.toStringAsFixed(1)}°'),
                _text('Yaw', '${c.yaw.value.toStringAsFixed(1)}°'),
                _text('Heading', '${c.heading.value.toStringAsFixed(1)}°'),
              ]),
            ),

            // Mission Info
            Obx(
              () => _section('📋 Mission', [
                _text('Waypoints', '${c.missionWps.length}'),
                _text(
                  'Type',
                  m.mode.value == MapMode.draw ? 'Planning' : 'Executing',
                ),
                _text('Status', c.missionStatus.value),
              ]),
            ),

            // Arming Errors (if any)
            Obx(
              () => c.armErrors.isNotEmpty
                  ? _section('⚠️ Arming Errors', [
                      ...c.armErrors.map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            e,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ], setMinHeight: false)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  String _gpsFixType(int type) {
    switch (type) {
      case 0:
        return '❌ No Fix';
      case 1:
        return '📍 Dead Reckoning';
      case 2:
        return '🔵 2D Fix';
      case 3:
        return '✅ 3D Fix';
      case 4:
        return '🎯 DGPS';
      case 5:
        return '🛰️ RTK Float';
      case 6:
        return '🌟 RTK Fixed';
      default:
        return 'Unknown';
    }
  }

  Widget _section(
    String title,
    List<Widget> children, {
    bool setMinHeight = true,
  }) {
    return Container(
      constraints: setMinHeight
          ? const BoxConstraints(minHeight: 170, minWidth: 200)
          : const BoxConstraints(minWidth: 200),
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: darkRed,
        borderRadius: BorderRadius.circular(12),
        gradient: LinearGradient(
          colors: [darkRed, lightRed],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: darkRed.withOpacity(0.3),
            blurRadius: 6,
            offset: const Offset(2, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const Divider(color: Colors.white70, height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _row(String label, bool ok) => Row(
    children: [
      Icon(Icons.circle, color: ok ? Colors.green : Colors.red, size: 12),
      const SizedBox(width: 8),
      Text(
        '$label: ${ok ? 'Connected' : 'Disconnected'}',
        style: TextStyle(
          fontSize: 12,
          fontWeight: ok ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    ],
  );

  Widget _text(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 13, color: Colors.white),
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          TextSpan(text: value),
        ],
      ),
    ),
  );

  Widget _button(
    String label, {
    required void Function()? onPressed,
    bool isActive = false,
  }) => ElevatedButton(
    onPressed: c.isPx4Connected.value ? onPressed : null,
    style: ElevatedButton.styleFrom(
      backgroundColor: isActive && c.isPx4Connected.value
          ? lightRed
          : Colors.white,
      elevation: 2,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: isActive && c.isPx4Connected.value ? Colors.white : darkRed,
        fontWeight: FontWeight.w600,
        fontSize: 14,
      ),
    ),
  );
}

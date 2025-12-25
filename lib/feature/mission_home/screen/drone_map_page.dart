import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:vayu_rakshak/model/waypoint.dart';
import 'package:vayu_rakshak/utils/colors.dart';
import '../controller/drone_controller.dart';
import '../controller/mission_controller.dart';

class DroneMapPage extends StatefulWidget {
  const DroneMapPage({super.key});

  @override
  State<DroneMapPage> createState() => _DroneMapPageState();
}

class _DroneMapPageState extends State<DroneMapPage> {
  final DroneController d = Get.find<DroneController>();
  late final MissionController m = Get.put(MissionController());
  final MapController mapCtrl = MapController();

  bool _alive = true;

  // Mission type selection
  final RxString missionType = 'local'.obs; // 'local' or 'gps'

  @override
  void dispose() {
    _alive = false;
    super.dispose();
  }

  LatLng _droneLL() {
    final lat = d.gpsLat.value;
    final lon = d.gpsLon.value;
    if (lat == 0.0 && lon == 0.0) return const LatLng(0, 0);
    return LatLng(lat, lon);
  }

  void _centerOn(LatLng target, double zoom) {
    if (!_alive || !m.mapReady.value) return;
    mapCtrl.move(target, zoom);
  }

  // NEW: Upload mission based on type
  void _uploadMission() {
    if (m.waypoints.isEmpty) {
      Get.snackbar(
        '⚠️ Warning',
        'No waypoints to upload',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    // First, sync waypoints to controller
    d.missionUploadFromLatLngList(
      m.waypoints.toList(),
      altM: m.defaultAltitude.value,
      speedMps: m.defaultSpeed.value,
    );

    // Then upload based on mission type
    if (missionType.value == 'local') {
      d.uploadLocalMission();
      Get.snackbar(
        '✅ Success',
        '${m.waypoints.length} local waypoints uploaded',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: darkRed,
        colorText: Colors.white,
      );
    } else {
      d.uploadGPSMission();
      Get.snackbar(
        '✅ Success',
        '${m.waypoints.length} GPS waypoints uploaded',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: darkRed,
        colorText: Colors.white,
      );
    }
  }

  // NEW: Start mission based on type
  void _startMission() {
    if (d.missionWps.isEmpty) {
      Get.snackbar(
        '⚠️ Warning',
        'Upload waypoints first!',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    if (missionType.value == 'local') {
      d.startLocalWaypointMission();
      Get.snackbar(
        '🚀 Mission Started',
        'Local NED waypoint mission',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: darkRed,
        colorText: Colors.white,
      );
    } else {
      d.startGPSGlobalMission();
      Get.snackbar(
        '🌍 Mission Started',
        'GPS Global mission',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: darkRed,
        colorText: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final init = _droneLL();
    return Scaffold(
      body: FlutterMap(
        mapController: mapCtrl,
        options: MapOptions(
          initialCenter: init,
          initialZoom: 17,
          minZoom: 2,
          maxZoom: 30,
          onMapReady: () {
            m.setMapReady();
            if (m.follow.value) _centerOn(_droneLL(), mapCtrl.camera.zoom);
          },
          onTap: (tapPos, latlng) {
            if (m.isDraw)
              m.addWaypoint(
                Waypoint(
                  lat: latlng.latitude,
                  lon: latlng.longitude,
                  alt: m.defaultAltitude.value,
                  speed: m.defaultSpeed.value,
                ),
              );
          },
          onPositionChanged: (camera, hasGesture) {
            if (hasGesture && m.follow.value) {
              m.follow.value = false;
            }
          },
          interactionOptions: const InteractionOptions(
            flags:
                InteractiveFlag.drag |
                InteractiveFlag.pinchZoom |
                InteractiveFlag.doubleTapZoom |
                InteractiveFlag.scrollWheelZoom |
                InteractiveFlag.flingAnimation,
            scrollWheelVelocity: 0.003,
            enableMultiFingerGestureRace: true,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.app',
            maxZoom: 30,
          ),

          // Route polyline
          Obx(
            () => m.waypoints.isNotEmpty
                ? PolylineLayer(
                    polylines: [
                      Polyline(
                        points: m.waypoints
                            .map((w) => LatLng(w.lat, w.lon))
                            .toList(),
                        color: Colors.blueAccent,
                        strokeWidth: 3.0,
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),

          // GPS Satellites indicator
          Container(
            width: 75,
            padding: const EdgeInsets.all(8.0),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.only(bottomRight: Radius.circular(12)),
              color: Colors.white,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                const Icon(Icons.satellite_alt, size: 25),
                SizedBox(width: 8),
                Obx(
                  () => Text(
                    d.gpsSats.value.toString(),
                    style: TextStyle(fontSize: 18, color: darkRed),
                  ),
                ),
              ],
            ),
          ),

          // Speed indicator
          Align(
            alignment: Alignment.bottomLeft,
            child: Container(
              padding: const EdgeInsets.all(8.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.only(topRight: Radius.circular(12)),
                color: Colors.white,
              ),
              child: Obx(
                () => Text(
                  '${d.speedKmh.value.toStringAsFixed(1)} km/h',
                  style: TextStyle(fontSize: 18, color: darkRed),
                ),
              ),
            ),
          ),

          // Zoom controls
          Align(
            alignment: Alignment.topRight,
            child: Container(
              width: 60,
              height: 100,
              padding: const EdgeInsets.all(2.0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                ),
                color: Colors.white,
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    tooltip: 'Zoom In',
                    onPressed: () {
                      if (!_alive || !m.mapReady.value) return;
                      final z = (mapCtrl.camera.zoom + 1).clamp(2.0, 30.0);
                      _centerOn(mapCtrl.camera.center, z);
                    },
                    icon: const Icon(Icons.zoom_in, size: 30),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Zoom Out',
                    onPressed: () {
                      if (!_alive || !m.mapReady.value) return;
                      final z = (mapCtrl.camera.zoom - 1).clamp(2.0, 30.0);
                      _centerOn(mapCtrl.camera.center, z);
                    },
                    icon: const Icon(Icons.zoom_out, size: 30),
                  ),
                ],
              ),
            ),
          ),

          // Markers (drone + waypoints)
          Obx(() {
            final markers = <Marker>[
              Marker(
                point: _droneLL(),
                width: 74,
                height: 74,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.navigation, color: Colors.red, size: 28),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${d.gpsLat.value.toStringAsFixed(5)}, ${d.gpsLon.value.toStringAsFixed(5)}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ...List.generate(m.waypoints.length, (i) {
                final p = m.waypoints[i];
                return Marker(
                  point: LatLng(p.lat, p.lon),
                  width: 48,
                  height: 48,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Icon(Icons.place, color: Colors.blue, size: 36),
                      Positioned(
                        right: -6,
                        bottom: -8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ];
            return MarkerLayer(markers: markers);
          }),
        ],
      ),

      // Bottom controls
      bottomNavigationBar: SafeArea(
        child: Container(
          constraints: BoxConstraints(maxHeight: 280),
          color: Colors.white,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    // DRAW MODE CONTROLS
                    Obx(
                      () => Visibility(
                        visible: m.isDraw,
                        child: Row(
                          children: [
                            // Mission Type Toggle
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(
                                color: darkRed.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Obx(
                                () => DropdownButton<String>(
                                  value: missionType.value,
                                  underline: SizedBox(),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'local',
                                      child: Text('📍 Local NED'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'gps',
                                      child: Text('🌍 GPS Global'),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    if (val != null) missionType.value = val;
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Upload button
                            SizedBox(
                              height: 41,
                              child: ElevatedButton.icon(
                                onPressed: _uploadMission,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: darkRed,
                                ),
                                icon: const Icon(Icons.upload),
                                label: const Text('Upload'),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Altitude input
                            SizedBox(
                              width: 130,
                              height: 41,
                              child: TextFormField(
                                initialValue: m.defaultAltitude.value
                                    .toString(),
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  labelText: "Altitude (m)",
                                  labelStyle: TextStyle(color: Colors.white70),
                                  filled: true,
                                  fillColor: darkRed,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                onChanged: (value) {
                                  m.defaultAltitude.value =
                                      double.tryParse(value) ?? 5.0;
                                },
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Speed input
                            SizedBox(
                              width: 130,
                              height: 41,
                              child: TextFormField(
                                initialValue: m.defaultSpeed.value.toString(),
                                keyboardType: TextInputType.number,
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white),
                                decoration: InputDecoration(
                                  labelText: "Speed (m/s)",
                                  labelStyle: TextStyle(color: Colors.white70),
                                  filled: true,
                                  fillColor: darkRed,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                                onChanged: (value) {
                                  m.defaultSpeed.value =
                                      double.tryParse(value) ?? 30.0;
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // MISSION CONTROL MODE
                    Obx(
                      () => Visibility(
                        visible: !m.isDraw,
                        child: Row(
                          children: [
                            // Start Mission
                            ElevatedButton.icon(
                              onPressed: _startMission,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                              ),
                              icon: const Icon(Icons.play_arrow),
                              label: Obx(
                                () => Text(
                                  missionType.value == 'local'
                                      ? 'Start Local'
                                      : 'Start GPS',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Stop Mission
                            OutlinedButton.icon(
                              onPressed: () => d.missionStop(disarm: false),
                              icon: const Icon(Icons.stop),
                              label: const Text('Stop'),
                            ),
                            const SizedBox(width: 8),

                            // Takeoff
                            ElevatedButton.icon(
                              onPressed: d.enableOffboard,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                              ),
                              icon: const Icon(Icons.flight_takeoff),
                              label: const Text('Takeoff'),
                            ),
                            const SizedBox(width: 8),

                            // Follow toggle
                            Row(
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(right: 6),
                                  child: Text('Follow'),
                                ),
                                Obx(
                                  () => Switch(
                                    value: m.follow.value,
                                    onChanged: (_) {
                                      if (!_alive) return;
                                      m.toggleFollow();
                                      if (m.mapReady.value && m.follow.value) {
                                        _centerOn(
                                          _droneLL(),
                                          mapCtrl.camera.zoom,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Undo/Clear buttons
                    Obx(
                      () => Visibility(
                        visible: m.isDraw,
                        child: Row(
                          children: [
                            Obx(
                              () => TextButton.icon(
                                onPressed: m.waypoints.isNotEmpty
                                    ? m.removeLast
                                    : null,
                                icon: const Icon(Icons.undo),
                                label: const Text('Undo'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Obx(
                              () => TextButton.icon(
                                onPressed: m.waypoints.isNotEmpty
                                    ? m.clearAll
                                    : null,
                                icon: const Icon(Icons.delete_outline),
                                label: const Text('Clear'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Waypoint List
              Obx(
                () => Visibility(
                  visible: m.waypoints.isNotEmpty && m.isDraw,
                  child: SizedBox(
                    height: 200,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Divider(color: darkRed),
                          ...m.waypoints.asMap().entries.map((entry) {
                            final index = entry.key;
                            final e = entry.value;
                            return Container(
                              margin: EdgeInsets.all(2),
                              padding: EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: darkRed,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    "${index + 1}. ",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  editableTextView(
                                    value: "Lat: ${e.lat.toStringAsFixed(7)}",
                                    hint: "Latitude",
                                    e: e,
                                  ),
                                  SizedBox(width: 15),
                                  editableTextView(
                                    value: "Lon: ${e.lon.toStringAsFixed(7)}",
                                    hint: "Longitude",
                                    e: e,
                                  ),
                                  SizedBox(width: 15),
                                  editableTextView(
                                    value: "Alt: ${e.alt}m",
                                    hint: "Altitude",
                                    editText: e.alt.toString(),
                                    isEditable: true,
                                    e: e,
                                  ),
                                  SizedBox(width: 15),
                                  editableTextView(
                                    value: "Spd: ${e.speed}m/s",
                                    hint: "Speed",
                                    editText: e.speed.toString(),
                                    isEditable: true,
                                    e: e,
                                  ),
                                  Spacer(),
                                  IconButton(
                                    icon: Icon(
                                      Icons.delete,
                                      color: Colors.white,
                                    ),
                                    onPressed: () =>
                                        m.waypoints.removeAt(index),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () {
          if (!_alive || !m.mapReady.value) return;
          _centerOn(_droneLL(), mapCtrl.camera.zoom);
        },
        child: const Icon(Icons.my_location),
      ),
    );
  }

  Widget editableTextView({
    required String value,
    required String hint,
    String editText = "",
    bool isEditable = false,
    required Waypoint e,
  }) {
    RxBool isEditEnable = false.obs;
    final TextEditingController textController = TextEditingController(
      text: editText,
    );

    return Obx(
      () => isEditEnable.value
          ? SizedBox(
              width: 100,
              height: 45,
              child: TextField(
                controller: textController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: hint,
                  filled: true,
                  fillColor: Colors.white.withOpacity(0.8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      Icons.check_circle_rounded,
                      color: darkRed,
                      size: 28,
                    ),
                    onPressed: () {
                      String newValue = textController.text.trim();
                      if (newValue.isEmpty) {
                        isEditEnable.value = false;
                        return;
                      }

                      double parsed = double.tryParse(newValue) ?? 0;

                      if (hint == "Altitude") {
                        e.alt = parsed;
                      } else if (hint == "Speed") {
                        e.speed = parsed;
                      }

                      m.waypoints.refresh();
                      isEditEnable.value = false;
                    },
                  ),
                ),
              ),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
                Visibility(
                  visible: isEditable,
                  child: IconButton(
                    onPressed: () {
                      textController.text = editText;
                      isEditEnable.value = true;
                    },
                    icon: Icon(Icons.edit_outlined, color: Colors.white),
                  ),
                ),
              ],
            ),
    );
  }
}

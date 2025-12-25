// mission_controller.dart
import 'package:get/get.dart';
import 'package:vayu_rakshak/model/waypoint.dart';

enum MapMode { move, draw, rviz }

class MissionController extends GetxController {
  final waypoints = <Waypoint>[].obs;
  final defaultSpeed = 20.0.obs;
  final defaultAltitude = 5.0.obs;
  final follow = true.obs;
  final zoom = 20.0.obs;
  final mapReady = false.obs;
  final mode = MapMode.move.obs; // default: Move Map

  void setMapReady() => mapReady.value = true;

  void setMode(MapMode m) => mode.value = m;
  bool get isDraw => mode.value == MapMode.draw;

  void addWaypoint(Waypoint p) => waypoints.add(p);
  void removeLast() { if (waypoints.isNotEmpty) waypoints.removeLast(); }
  void clearAll() => waypoints.clear();
  void moveWaypoint(int index, Waypoint p) {
    if (index >= 0 && index < waypoints.length) waypoints[index] = p;
  }
  void setZoom(double z) => zoom.value = z.clamp(2.0, 30.0);
  void toggleFollow() => follow.value = !follow.value;
}

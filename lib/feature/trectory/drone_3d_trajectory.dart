import 'package:flutter/material.dart';
import 'package:flutter_cube/flutter_cube.dart';
import 'package:get/get.dart';
import 'package:vayu_rakshak/feature/mission_home/controller/drone_controller.dart';

class Drone3DTrajectory extends StatefulWidget {
  const Drone3DTrajectory({super.key});

  @override
  State<Drone3DTrajectory> createState() => _Drone3DTrajectoryState();
}

class _Drone3DTrajectoryState extends State<Drone3DTrajectory> {
  final c = Get.find<DroneController>();
  final List<Vector3> pathPoints = [];

  @override
  void initState() {
    super.initState();

    // Update trajectory every 500ms
    ever(c.posX, (_) => _updateTrajectory());
  }

  void _updateTrajectory() {
    // NED to visualization coordinates (flip Z for proper visualization)
    final point = Vector3(
      c.posX.value,
      c.posY.value,
      -c.posZ.value, // Flip down to up
    );

    setState(() {
      pathPoints.add(point);
      // Keep last 500 points
      if (pathPoints.length > 500) {
        pathPoints.removeAt(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '🎯 3D Flight Path',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Obx(() => Text(
                  '${pathPoints.length} points | Alt: ${(-c.posZ.value).toStringAsFixed(2)}m',
                  style: const TextStyle(fontSize: 12),
                )),
              ],
            ),
          ),
          Expanded(
            child: Cube(
              onSceneCreated: (Scene scene) {
                // Only zoom can be modified after creation
                scene.camera.zoom = 10;
              },
              interactive: true,
            ),
          ),
        ],
      ),
    );
  }
}

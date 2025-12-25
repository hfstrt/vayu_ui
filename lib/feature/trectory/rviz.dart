import 'dart:math';
import 'package:flutter/material.dart';
import '../../utils/app_importer.dart';
import '../mission_home/controller/drone_controller.dart';

class RViz extends StatefulWidget {
  RViz({super.key});
  final c = Get.find<DroneController>();

  @override
  State<RViz> createState() => _RVizState();
}

class _RVizState extends State<RViz> with TickerProviderStateMixin {
  late AnimationController _controller;

  double yaw = 0.0;      // radians, rotate around Y
  double pitch = 0.0;    // radians, rotate around X
  double _zoom = 1.0;

  Offset _lastFocalPoint = Offset.zero;
  double _baseZoom = 1.0;
  double _currentScale = 1.0;

  // Slider ranges
  static const double _yawMin = -pi;
  static const double _yawMax = pi;
  static const double _pitchMin = -2 * pi; // -360°
  static const double _pitchMax =  2 * pi; // +360°

  // Degrees -> radians helper
  double _deg(double d) => d * pi / 180.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 50),
      vsync: this,
    );

    // Default camera orientation (in degrees) - YOUR VALUES
    yaw = _deg(-180);   // -180°
    pitch = _deg(-110); // -110°
    _zoom = 1.0;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Slider-safe values (prevent assertion)
  double get _yawForSlider => yaw.clamp(_yawMin, _yawMax);
  double get _pitchForSlider => pitch.clamp(_pitchMin, _pitchMax);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: Colors.black,
        child: Column(
          children: [
            // Reset button in top-right
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      yaw = _deg(-180);   // radians, rotate around Y
                      pitch = _deg(-110); // radians, rotate around X
                      _zoom = 1.0;
                    });
                  },
                  child: const Text('Reset View'),
                ),
              ),
            ),

            // Center block: yaw slider left, 3D view, pitch slider right
            Expanded(
              child: Row(
                children: [
                  // Left: Yaw vertical slider
                  SizedBox(
                    width: 48,
                    child: Column(
                      children: [
                        const Text('Yaw', style: TextStyle(color: Colors.white, fontSize: 12)),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: -1,
                            child: Slider(
                              min: _yawMin,
                              max: _yawMax,
                              value: _yawForSlider,
                              onChanged: (v) {
                                setState(() {
                                  yaw = v;
                                });
                              },
                            ),
                          ),
                        ),
                        Text(
                          '${(yaw * 180 / pi).toStringAsFixed(0)}°',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),
                  ),

                  // Center: 3D view with gestures
                  Expanded(
                    child: GestureDetector(
                      onScaleStart: (details) {
                        _lastFocalPoint = details.focalPoint;
                        _currentScale = 1.0;
                        _baseZoom = _zoom;
                      },
                      onScaleUpdate: (details) {
                        final delta = details.focalPoint - _lastFocalPoint;
                        _lastFocalPoint = details.focalPoint;

                        // Drag to rotate
                        yaw -= delta.dx * 0.005;
                        pitch -= delta.dy * 0.005;

                        // Wrap yaw into -pi..pi
                        if (yaw > pi) yaw -= 2 * pi;
                        if (yaw < -pi) yaw += 2 * pi;
                        // Wrap pitch into -2pi..2pi (full 360+)
                        if (pitch > 2 * pi) pitch -= 2 * pi;
                        if (pitch < -2 * pi) pitch += 2 * pi;

                        // Pinch to zoom (YOUR RANGE)
                        if (details.pointerCount >= 2) {
                          _currentScale = details.scale;
                          _zoom = (_baseZoom * _currentScale).clamp(0.3, 30.0);
                        }

                        setState(() {});
                      },
                      onScaleEnd: (_) {
                        _currentScale = 1.0;
                      },
                      child: Obx(() {
                        final size = Size(
                          MediaQuery.of(context).size.width - 96,
                          MediaQuery.of(context).size.height - 260,
                        );

                        return RepaintBoundary(
                          child: CustomPaint(
                            size: size,
                            painter: Trajectory3DPainter(
                              points: widget.c.positionHistory.toList(),
                              currentPos: DronePoint(
                                widget.c.posX.value,
                                widget.c.posY.value,
                                widget.c.posZ.value,
                                DateTime.now(),
                              ),
                              yaw: yaw,
                              pitch: pitch,
                              zoom: _zoom,
                            ),
                          ),
                        );
                      }),
                    ),
                  ),

                  // Right: Pitch vertical slider (full 360)
                  SizedBox(
                    width: 48,
                    child: Column(
                      children: [
                        const Text('Pitch', style: TextStyle(color: Colors.white, fontSize: 12)),
                        Expanded(
                          child: RotatedBox(
                            quarterTurns: -1,
                            child: Slider(
                              min: _pitchMin,
                              max: _pitchMax,
                              value: _pitchForSlider,
                              onChanged: (v) {
                                setState(() {
                                  pitch = v;
                                });
                              },
                            ),
                          ),
                        ),
                        Text(
                          '${(pitch * 180 / pi).toStringAsFixed(0)}°',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Bottom: zoom slider (YOUR RANGE 0.3..30)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(
                        width: 40,
                        child: Text('Zoom', style: TextStyle(color: Colors.white)),
                      ),
                      Expanded(
                        child: Slider(
                          min: 0.3,
                          max: 30.0,
                          value: _zoom,
                          onChanged: (v) => setState(() => _zoom = v),
                        ),
                      ),
                      SizedBox(
                        width: 60,
                        child: Text(
                          _zoom.toStringAsFixed(2),
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Trajectory3DPainter extends CustomPainter {
  final List<DronePoint> points;
  final DronePoint? currentPos;
  final double yaw, pitch, zoom;

  Trajectory3DPainter({
    required this.points,
    this.currentPos,
    required this.yaw,
    required this.pitch,
    required this.zoom,
  });

  static const double worldToPx = 1.0; // meters -> pixels

  // 3D rotation, orthographic projection; NED z<0 => up
  Offset _project(double x, double y, double z) {
    // Invert NED Z so up is positive
    z = -z;

    x *= worldToPx;
    y *= worldToPx;
    z *= worldToPx;

    // Rotate around Y (yaw)
    final cy = cos(yaw);
    final sy = sin(yaw);
    final x1 = x * cy - z * sy;
    final z1 = x * sy + z * cy;

    // Rotate around X (pitch)
    final cp = cos(pitch);
    final sp = sin(pitch);
    final y1 = y * cp - z1 * sp;

    // Orthographic projection
    return Offset(x1, y1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Draw axes FIRST at origin so they appear behind
    _drawAxes(canvas, Offset.zero);

    // Origin: first point
    final ox = points.first.x;
    final oy = points.first.y;
    final oz = points.first.z;

    final pathPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    bool first = true;

    for (int i = 0; i < points.length; i++) {
      final p = points[i];

      pathPaint
        ..color = Colors.yellow
        ..strokeWidth = 1;

      final proj = _project(p.x - ox, p.y - oy, p.z - oz);
      final o = Offset(proj.dx * zoom, proj.dy * zoom);

      if (first) {
        path.moveTo(o.dx, o.dy);
        first = false;
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }

    canvas.drawPath(path, pathPaint);

    if (currentPos != null) {
      final proj = _project(
        currentPos!.x - ox,
        currentPos!.y - oy,
        currentPos!.z - oz,
      );
      final o = Offset(proj.dx * zoom, proj.dy * zoom);

      canvas.drawCircle(
        o,
        2,
        Paint()
          ..color = Colors.red
          ..style = PaintingStyle.fill,
      );
    }

    canvas.restore();
  }

  void _drawAxes(Canvas canvas, Offset origin) {
    final axisPaint = Paint()
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;

    const double axisLen = 40.0;

    // X axis (green)
    axisPaint.color = Colors.green.withOpacity(0.6);
    final xEnd = _project(axisLen, 0, 0);
    canvas.drawLine(
      origin,
      origin + Offset(xEnd.dx * zoom, xEnd.dy * zoom),
      axisPaint,
    );

    // Y axis (red)
    axisPaint.color = Colors.red.withOpacity(0.6);
    final yEnd = _project(0, axisLen, 0);
    canvas.drawLine(
      origin,
      origin + Offset(yEnd.dx * zoom, yEnd.dy * zoom),
      axisPaint,
    );

    // Z axis (blue, up)
    axisPaint.color = Colors.blue.withOpacity(0.6);
    final zEnd = _project(0, 0, -axisLen);
    canvas.drawLine(
      origin,
      origin + Offset(zEnd.dx * zoom, zEnd.dy * zoom),
      axisPaint,
    );
  }

  @override
  bool shouldRepaint(covariant Trajectory3DPainter old) {
    return old.points != points ||
        old.currentPos != currentPos ||
        old.yaw != yaw ||
        old.pitch != pitch ||
        old.zoom != zoom;
  }
}

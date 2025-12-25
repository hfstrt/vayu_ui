import 'dart:async';

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:get/get.dart';
import 'package:flutter/scheduler.dart';
import '../../../utils/colors.dart';
import '../mission_home/controller/drone_controller.dart';

class RealtimeDroneGraphs extends StatefulWidget {
  const RealtimeDroneGraphs({super.key});

  @override
  State<RealtimeDroneGraphs> createState() => _RealtimeDroneGraphsState();
}

class _RealtimeDroneGraphsState extends State<RealtimeDroneGraphs> {
  final c = Get.find<DroneController>();

  // Data storage for graphs
  final List<FlSpot> altitudeData = [];
  final List<FlSpot> northData = [];
  final List<FlSpot> eastData = [];
  final List<FlSpot> speedData = [];
  final List<FlSpot> headingData = [];

  double timeCounter = 0;
  Timer? updateTimer;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();

    // Update graph every 200ms (5 Hz)
    updateTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (!_isUpdating && mounted) {
        _scheduleUpdate();
      }
    });
  }

  @override
  void dispose() {
    updateTimer?.cancel();
    super.dispose();
  }

  void _scheduleUpdate() {
    _isUpdating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _updateData();
        _isUpdating = false;
      }
    });
  }

  void _updateData() {
    if (!mounted) return;

    setState(() {
      timeCounter += 0.2; // 200ms intervals

      // Altitude (negative Z since NED down is positive)
      altitudeData.add(FlSpot(timeCounter, -c.posZ.value));

      // North position (X)
      northData.add(FlSpot(timeCounter, c.posX.value));

      // East position (Y)
      eastData.add(FlSpot(timeCounter, c.posY.value));

      // Speed
      speedData.add(FlSpot(timeCounter, c.speedMps.value));

      // Heading (0-360°)
      headingData.add(FlSpot(timeCounter, c.heading.value));

      // Keep last 30 seconds (150 points at 5 Hz)
      const maxPoints = 150;
      if (altitudeData.length > maxPoints) {
        altitudeData.removeAt(0);
        northData.removeAt(0);
        eastData.removeAt(0);
        speedData.removeAt(0);
        headingData.removeAt(0);

        // Shift time axis
        final offset = altitudeData.first.x;
        for (int i = 0; i < altitudeData.length; i++) {
          altitudeData[i] = FlSpot(altitudeData[i].x - offset, altitudeData[i].y);
          northData[i] = FlSpot(northData[i].x - offset, northData[i].y);
          eastData[i] = FlSpot(eastData[i].x - offset, eastData[i].y);
          speedData[i] = FlSpot(speedData[i].x - offset, speedData[i].y);
          headingData[i] = FlSpot(headingData[i].x - offset, headingData[i].y);
        }
        timeCounter = altitudeData.last.x;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '📊 Real-Time Telemetry',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Obx(() => Text(
                'Alt: ${(-c.posZ.value).toStringAsFixed(2)}m | Spd: ${c.speedMps.value.toStringAsFixed(1)} m/s',
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              )),
            ],
          ),
          const SizedBox(height: 16),

          // Graphs in 2x3 grid
          Expanded(
            child: Row(
              children: [
                // Left column
                Expanded(
                  child: Column(
                    children: [
                      Expanded(child: _buildAltitudeGraph()),
                      const SizedBox(height: 8),
                      Expanded(child: _buildPositionGraph()),
                      const SizedBox(height: 8),
                      Expanded(child: _buildSpeedGraph()),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Right column - 3D trajectory
                Expanded(
                  child: _build3DTrajectory(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAltitudeGraph() {
    return _buildGraphCard(
      title: '⬆️ Altitude',
      data: altitudeData,
      color: darkRed,
      unit: 'm',
      minY: null,
      maxY: null,
    );
  }

  Widget _buildPositionGraph() {
    return _buildGraphCard(
      title: '📍 Position (N/E)',
      data: northData,
      secondaryData: eastData,
      color: Colors.blue,
      secondaryColor: Colors.green,
      unit: 'm',
      showLegend: true,
      legendLabels: ['North', 'East'],
    );
  }

  Widget _buildSpeedGraph() {
    return _buildGraphCard(
      title: '💨 Speed',
      data: speedData,
      color: Colors.orange,
      unit: 'm/s',
      minY: 0,
    );
  }

  Widget _buildGraphCard({
    required String title,
    required List<FlSpot> data,
    List<FlSpot>? secondaryData,
    required Color color,
    Color? secondaryColor,
    required String unit,
    double? minY,
    double? maxY,
    bool showLegend = false,
    List<String>? legendLabels,
  }) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              if (showLegend && legendLabels != null)
                Row(
                  children: [
                    _legendItem(color, legendLabels[0]),
                    const SizedBox(width: 8),
                    if (secondaryColor != null)
                      _legendItem(secondaryColor, legendLabels[1]),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: data.isEmpty
                ? const Center(
              child: Text(
                'Waiting for data...',
                style: TextStyle(color: Colors.grey, fontSize: 11),
              ),
            )
                : LineChart(
              LineChartData(
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: true,
                  horizontalInterval: null,
                  verticalInterval: null,
                  getDrawingHorizontalLine: (value) => FlLine(
                    color: Colors.grey.withOpacity(0.2),
                    strokeWidth: 1,
                  ),
                  getDrawingVerticalLine: (value) => FlLine(
                    color: Colors.grey.withOpacity(0.2),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 35,
                      getTitlesWidget: (value, meta) => Text(
                        value.toStringAsFixed(0),
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 20,
                      interval: 5,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.toInt()}s',
                        style: const TextStyle(fontSize: 9),
                      ),
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
                borderData: FlBorderData(
                  show: true,
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                lineTouchData: LineTouchData(
                  enabled: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (spots) {
                      return spots.map((spot) {
                        return LineTooltipItem(
                          '${spot.y.toStringAsFixed(2)} $unit',
                          const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: data,
                    isCurved: true,
                    color: color,
                    barWidth: 2,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: color.withOpacity(0.1),
                    ),
                  ),
                  if (secondaryData != null && secondaryColor != null)
                    LineChartBarData(
                      spots: secondaryData,
                      isCurved: true,
                      color: secondaryColor,
                      barWidth: 2,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: secondaryColor.withOpacity(0.1),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String label) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10)),
      ],
    );
  }

  Widget _build3DTrajectory() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🎯 3D Trajectory',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: CustomPaint(
              painter: Trajectory3DPainter(
                northData: northData,
                eastData: eastData,
                altitudeData: altitudeData,
              ),
              child: Container(),
            ),
          ),
        ],
      ),
    );
  }
}

// Keep the Trajectory3DPainter class exactly as before
class Trajectory3DPainter extends CustomPainter {
  final List<FlSpot> northData;
  final List<FlSpot> eastData;
  final List<FlSpot> altitudeData;

  Trajectory3DPainter({
    required this.northData,
    required this.eastData,
    required this.altitudeData,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (northData.length < 2) return;

    // Draw 3D grid
    _drawGrid(canvas, size);

    // Calculate bounds
    final bounds = _calculateBounds();
    final scale = _calculateScale(size, bounds);
    final center = Offset(size.width / 2, size.height / 2);

    // Draw shadow (XY plane projection)
    final shadowPaint = Paint()
      ..color = Colors.grey.withOpacity(0.3)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final shadowPath = Path();
    for (int i = 0; i < northData.length; i++) {
      final x = center.dx + northData[i].y * scale;
      final y = center.dy + eastData[i].y * scale;

      if (i == 0) {
        shadowPath.moveTo(x, y);
      } else {
        shadowPath.lineTo(x, y);
      }
    }
    canvas.drawPath(shadowPath, shadowPaint);

    // Draw 3D trajectory with altitude
    final pathPaint = Paint()
      ..color = Colors.blue
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    final path = Path();
    for (int i = 0; i < northData.length; i++) {
      final x = center.dx + northData[i].y * scale;
      final y = center.dy + eastData[i].y * scale - altitudeData[i].y * scale * 0.5;

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path, pathPaint);

    // Draw current position
    if (northData.isNotEmpty) {
      final x = center.dx + northData.last.y * scale;
      final y = center.dy + eastData.last.y * scale - altitudeData.last.y * scale * 0.5;

      final positionPaint = Paint()
        ..color = Colors.red
        ..style = PaintingStyle.fill;

      canvas.drawCircle(Offset(x, y), 6, positionPaint);

      // Draw altitude line
      final altLinePaint = Paint()
        ..color = Colors.red.withOpacity(0.5)
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;

      final groundX = center.dx + northData.last.y * scale;
      final groundY = center.dy + eastData.last.y * scale;

      canvas.drawLine(Offset(x, y), Offset(groundX, groundY), altLinePaint);
    }
  }

  void _drawGrid(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = Colors.grey.withOpacity(0.15)
      ..strokeWidth = 1;

    const divisions = 8;
    final stepX = size.width / divisions;
    final stepY = size.height / divisions;

    for (int i = 0; i <= divisions; i++) {
      canvas.drawLine(
        Offset(i * stepX, 0),
        Offset(i * stepX, size.height),
        gridPaint,
      );
      canvas.drawLine(
        Offset(0, i * stepY),
        Offset(size.width, i * stepY),
        gridPaint,
      );
    }

    // Center axes
    final axisPaint = Paint()
      ..color = Colors.grey.withOpacity(0.4)
      ..strokeWidth = 2;

    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      axisPaint,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      axisPaint,
    );
  }

  Map<String, double> _calculateBounds() {
    if (northData.isEmpty) {
      return {'minN': -5, 'maxN': 5, 'minE': -5, 'maxE': 5};
    }

    double minN = northData.first.y;
    double maxN = northData.first.y;
    double minE = eastData.first.y;
    double maxE = eastData.first.y;

    for (int i = 0; i < northData.length; i++) {
      if (northData[i].y < minN) minN = northData[i].y;
      if (northData[i].y > maxN) maxN = northData[i].y;
      if (eastData[i].y < minE) minE = eastData[i].y;
      if (eastData[i].y > maxE) maxE = eastData[i].y;
    }

    const padding = 2.0;
    return {
      'minN': minN - padding,
      'maxN': maxN + padding,
      'minE': minE - padding,
      'maxE': maxE + padding,
    };
  }

  double _calculateScale(Size size, Map<String, double> bounds) {
    final rangeN = bounds['maxN']! - bounds['minN']!;
    final rangeE = bounds['maxE']! - bounds['minE']!;

    if (rangeN == 0 || rangeE == 0) return 20.0;

    final scaleN = (size.width * 0.7) / rangeN;
    final scaleE = (size.height * 0.7) / rangeE;

    return scaleN < scaleE ? scaleN : scaleE;
  }

  @override
  bool shouldRepaint(Trajectory3DPainter oldDelegate) => true;
}

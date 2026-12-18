import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Courbe néon (fl_chart) à axe vertical automatique.
class NeonChart extends StatelessWidget {
  final List<double?> values; // une valeur par point (null = trou)
  final Color color;
  final int decimals;
  final double? minHint;
  final double? maxHint;
  final double height;

  const NeonChart({
    super.key,
    required this.values,
    required this.color,
    this.decimals = 0,
    this.minHint,
    this.maxHint,
    this.height = 170,
  });

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[];
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v != null) spots.add(FlSpot(i.toDouble(), v));
    }
    if (spots.length < 2) {
      return SizedBox(
        height: height,
        child: Center(child: Text('En attente de mesures…', style: GG.body(13, color: GG.muted))),
      );
    }
    var lo = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    var hi = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    if (minHint != null && minHint! < lo) lo = minHint!;
    if (maxHint != null && maxHint! > hi) hi = maxHint!;
    var span = hi - lo;
    if (span < 1e-6) span = 1;
    final pad = span * 0.15;
    final minY = lo - pad;
    final maxY = hi + pad;
    final interval = (maxY - minY) / 4;

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: (values.length - 1).toDouble(),
          minY: minY,
          maxY: maxY,
          clipData: const FlClipData.all(),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: interval,
            getDrawingHorizontalLine: (v) => FlLine(color: GG.a(GG.neon, 0.09), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 38,
                interval: interval,
                getTitlesWidget: (v, meta) => Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text(v.toStringAsFixed(decimals),
                      textAlign: TextAlign.right, style: GG.body(10.5, color: GG.muted)),
                ),
              ),
            ),
          ),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.2,
              preventCurveOverShooting: true,
              color: color,
              barWidth: 2.6,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: GG.a(color, 0.12)),
            ),
          ],
        ),
      ),
    );
  }
}

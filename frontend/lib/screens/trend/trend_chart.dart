import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:food_science_app/services/trends.dart';

/// 7/14/28 Day Moving Average
List<double> _sma(List<double> xs, int window) {
  if (xs.isEmpty || window <= 1) return xs;
  final out = <double>[];
  double sum = 0;
  for (int i = 0; i < xs.length; i++) {
    sum += xs[i];
    if (i >= window) sum -= xs[i - window];
    final len = i + 1 < window ? i + 1 : window;
    out.add(sum / len);
  }
  return out;
}

double _niceUpper(double x) {
  if (x <= 0) return 30;
  final p = math.pow(10, (math.log(x) / math.ln10).floor());
  final n = (x / p).ceil();
  return (n * p).toDouble();
}

int _niceStep(int raw) {
  if (raw <= 1) return 1;
  if (raw <= 2) return 2;
  if (raw <= 3) return 3;
  if (raw <= 5) return 5;
  if (raw <= 7) return 7;
  if (raw <= 10) return 10;
  return 14;
}

/// Fault-tolerant mapping of target key names
double _goal(Map<String, num> goals, String logicalKey) {
  const candidates = {
    'calories': ['kcal', 'calories', 'energy', 'energy_kcal'],
    'protein_g': ['protein', 'protein_g', 'proteinG'],
    'fiber_g': ['fiber', 'fiber_g', 'fiberG'],
    'fat_g': ['fat', 'fat_g', 'fatG'],
  };
  final list = candidates[logicalKey] ?? const [];
  for (final k in list) {
    final v = goals[k];
    if (v != null && v > 0) return v.toDouble();
  }
  return 0.0;
}

class TrendChartCard extends StatelessWidget {
  final TrendsPayload payload;
  final TrendRange range;
  const TrendChartCard({super.key, required this.payload, required this.range});

  LineChartBarData _line(List<FlSpot> s, Color c, double w) => LineChartBarData(
        spots: s,
        isCurved: true,
        color: c,
        barWidth: w,
        dotData: FlDotData(show: false),
        isStrokeCapRound: true,
      );

  @override
  Widget build(BuildContext context) {
    // days：Find the shortest length of all series to avoid going out of bounds.
    final days = payload.seriesDaily.values.map((l) => l.length).reduce(math.min);
    if (days <= 0) {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        color: Colors.white,
        child: const SizedBox(height: 220, child: Center(child: Text('No data'))),
      );
    }

    // X-axis label
    final labels = [for (int i = 0; i < days; i++) payload.start.add(Duration(days: i))];

    // Read daily data
    List<double> daily(String k) {
      final xs = payload.seriesDaily[k] ?? const <TrendPoint>[];
      return [for (int i = 0; i < days; i++) (i < xs.length ? xs[i].value : 0.0)];
    }

    // 7/14/28 days
    final w = (range == TrendRange.w4) ? 28 : (range == TrendRange.w2 ? 14 : 7);

    // Percentage of completion (current value ÷ target)
    List<double> toPct(List<double> xs, String logicalKey) {
      final g = _goal(payload.goalsDaily, logicalKey);
      if (g <= 0) return List.filled(xs.length, 0);
      return [for (final v in xs) (v / g) * 100];
    }

    final calPct = toPct(_sma(daily('calories'), w), 'calories');
    final proPct = toPct(_sma(daily('protein_g'), w), 'protein_g');
    final fibPct = toPct(_sma(daily('fiber_g'),   w), 'fiber_g');
    final fatPct = toPct(_sma(daily('fat_g'),     w), 'fat_g');

    final rawMax = [...calPct, ...proPct, ...fibPct, ...fatPct].fold(0.0, (p, v) => v > p ? v : p);
    final double maxY = rawMax < 30 ? 30 : _niceUpper(rawMax);

    List<FlSpot> spots(List<double> v) => [
          for (int i = 0; i < v.length; i++) FlSpot(i.toDouble(), v[i].isFinite ? v[i] : 0),
        ];

    // X-axis ：Calculate the step based on the available width and the number of days.
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
        child: Column(
          children: [
            SizedBox(
              height: 220,
              child: LayoutBuilder(
                builder: (context, box) {
                  final labelWidth = 40.0;
                  final maxLabels = (box.maxWidth / labelWidth).floor().clamp(2, 12);
                  final raw = (days / maxLabels).ceil();
                  var step = _niceStep(raw);
                  if (range == TrendRange.w1 && step < 2) step = 2; 

                  return LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: (days - 1).toDouble(),
                      minY: 0,
                      maxY: maxY,
                      gridData: FlGridData(
                        show: true,
                        horizontalInterval: (maxY / 5),
                        drawVerticalLine: true,
                      ),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: 100,
                            color: Colors.black54,
                            strokeWidth: 1.0,
                            dashArray: const [6, 4],
                          ),
                        ],
                      ),
                      titlesData: FlTitlesData(
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 44,
                            getTitlesWidget: (v, meta) => Text('${v.toInt()}%', style: const TextStyle(fontSize: 10)),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 22,
                            interval: 1, // Only integer callback
                            getTitlesWidget: (v, meta) {
                              if (v % 1 != 0) return const SizedBox.shrink(); 
                              final i = v.toInt();
                              if (i < 0 || i >= labels.length) return const SizedBox.shrink();

                              final show = (i % step == 0) || i == 0 || i == (days - 1);
                              if (!show) return const SizedBox.shrink();

                              final d = labels[i];
                              return Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text('${d.month}/${d.day}', style: const TextStyle(fontSize: 10)),
                              );
                            },
                          ),
                        ),
                        rightTitles: const AxisTitles(),
                        topTitles: const AxisTitles(),
                      ),
                      borderData: FlBorderData(show: false),
                      lineBarsData: [
                        _line(spots(calPct), Colors.blue,   3),
                        _line(spots(proPct), Colors.indigo, 3),
                        _line(spots(fibPct), Colors.orange, 3),
                        _line(spots(fatPct), Colors.green,  3),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 16,
              children: [
                _LegendDot(color: Colors.blue, label: 'Calories'),
                _LegendDot(color: Colors.indigo, label: 'Protein'),
                _LegendDot(color: Colors.orange, label: 'Fiber'),
                _LegendDot(color: Colors.green, label: 'Fat'),
              ],
            ),
            const SizedBox(height: 4),
            const Center(
              child: Text('Black dashed = Goal (100%)', style: TextStyle(fontSize: 11, color: Colors.black54)),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

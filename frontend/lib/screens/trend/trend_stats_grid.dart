import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:food_science_app/services/trends.dart';

class TrendStatsGrid extends StatelessWidget {
  final TrendsPayload payload;
  final TrendRange range;
  const TrendStatsGrid({super.key, required this.payload, required this.range});

  @override
  Widget build(BuildContext context) {
    final shortest =
        payload.seriesDaily.values.map((l) => l.length).reduce(math.min);
    if (shortest <= 0) return const ZeroStatsGrid();

    List<double> daily(String k) =>
        payload.seriesDaily[k]!.take(shortest).map((p) => p.value).toList();

    final cal = daily('calories');
    final pro = daily('protein_g');
    final fib = daily('fiber_g');
    final fat = daily('fat_g');

    // 有摄入天数（否则用总天数）
    int activeDays = 0;
    for (int i = 0; i < shortest; i++) {
      if (cal[i] > 0 || pro[i] > 0 || fib[i] > 0 || fat[i] > 0) activeDays++;
    }
    final denom = (activeDays > 0 ? activeDays : shortest).toDouble();

    double sum(List<double> xs) => xs.fold(0.0, (p, v) => p + v);

    final avgs = <String, double>{
      'calories': sum(cal) / denom,
      'protein_g': sum(pro) / denom,
      'fiber_g': sum(fib) / denom,
      'fat_g': sum(fat) / denom,
    };

    // 读目标（多键兜底）
    double goal(List<String> keys) {
      for (final k in keys) {
        final v = payload.goalsDaily[k];
        if (v != null && v > 0) return v.toDouble();
      }
      return 0.0;
    }

    double pctAvg(String k) {
      final keys = {
        'calories': ['kcal', 'calories', 'energy', 'energy_kcal'],
        'protein_g': ['protein', 'protein_g', 'proteinG'],
        'fiber_g': ['fiber', 'fiber_g', 'fiberG'],
        'fat_g': ['fat', 'fat_g', 'fatG'],
      }[k]!;
      final tgt = goal(keys);
      if (tgt <= 0) return 0;
      return avgs[k]! / tgt; // 文本用真实比例；进度条再 clamp
    }

    // 避免不同系统字体导致溢出
    final scale = MediaQuery.textScaleFactorOf(context);
    final cardHeight = (160 * scale).clamp(160.0, 190.0);

    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: cardHeight,
        crossAxisSpacing: 12,
        mainAxisSpacing: 16,
      ),
      children: [
        _StatCard(
          title: 'Calories',
          unit: 'kcal/day',
          value: avgs['calories']!,
          percent: pctAvg('calories'),
          color: Colors.blue,
        ),
        _StatCard(
          title: 'Protein',
          unit: 'g/day',
          value: avgs['protein_g']!,
          percent: pctAvg('protein_g'),
          color: Colors.indigo,
        ),
        _StatCard(
          title: 'Fiber',
          unit: 'g/day',
          value: avgs['fiber_g']!,
          percent: pctAvg('fiber_g'),
          color: Colors.orange,
        ),
        _StatCard(
          title: 'Fat',
          unit: 'g/day',
          value: avgs['fat_g']!,
          percent: pctAvg('fat_g'),
          color: Colors.green,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title, unit;
  final double value, percent; // 进度条会 clamp 到 0..1
  final Color color;
  const _StatCard({
    required this.title,
    required this.unit,
    required this.value,
    required this.percent,
    required this.color,
  });

  String _fmt(num v) => v.toStringAsFixed(v % 1 == 0 ? 0 : 1);

  @override
  Widget build(BuildContext context) {
    final pctText =
        '${(percent.isFinite ? (percent * 100) : 0).clamp(0, 999).toStringAsFixed(0)}%';
    final valueText = _fmt(value);

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 数值 + 单位（与参考图一致）
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    valueText,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 6),

            // 标题
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),

            const SizedBox(height: 14),

            // 进度条（独占一行）
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: percent.isFinite ? percent.clamp(0, 1.0) : 0.0,
                minHeight: 8,
                backgroundColor: const Color(0xFFE6E8EB),
                valueColor: AlwaysStoppedAnimation<Color>(color),
              ),
            ),

            const SizedBox(height: 6),

            // 百分比：在进度条“下方且右对齐”
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                pctText,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 全零占位（同布局/高度）
class ZeroStatsGrid extends StatelessWidget {
  const ZeroStatsGrid({super.key});
  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScaleFactorOf(context);
    final cardHeight = (160 * scale).clamp(160.0, 190.0);

    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisExtent: cardHeight,
        crossAxisSpacing: 12,
        mainAxisSpacing: 16,
      ),
      children: const [
        _StatCard(title: 'Calories', unit: 'kcal/day', value: 0, percent: 0, color: Colors.blue),
        _StatCard(title: 'Protein',  unit: 'g/day',    value: 0, percent: 0, color: Colors.indigo),
        _StatCard(title: 'Fiber',    unit: 'g/day',    value: 0, percent: 0, color: Colors.orange),
        _StatCard(title: 'Fat',      unit: 'g/day',    value: 0, percent: 0, color: Colors.green),
      ],
    );
  }
}

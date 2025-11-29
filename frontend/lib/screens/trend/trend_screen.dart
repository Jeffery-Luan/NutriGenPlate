import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:food_science_app/services/locator.dart';
import 'package:food_science_app/services/trends.dart';
import 'package:food_science_app/providers/food_log_provider.dart';
import 'package:food_science_app/widgets/week_calendar.dart';
import 'package:food_science_app/screens/trend/ai_recommendation_card.dart';

import 'trend_chart.dart';
import 'trend_stats_grid.dart';
import 'day_food_log_list.dart';

class TrendScreen extends StatefulWidget {
  const TrendScreen({super.key});
  @override
  State<TrendScreen> createState() => _TrendScreenState();
}

class _TrendScreenState extends State<TrendScreen> {
  TrendRange _range = TrendRange.w1;
  bool _loading = true;
  TrendsPayload? _data;
  DateTime _selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadData(bustCache: true);
  }

  Future<void> _loadData({bool bustCache = false}) async {
    setState(() => _loading = true);
    try {
      final userGoals = context.read<FoodLogProvider>().goals;
      final res = await makeTrendsRepo().fetchTrends(range: _range, goals: userGoals);
      final merged = _mergeLocalLogsIntoTrends(res);
      if (!mounted) return;
      setState(() => _data = merged);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Load trends failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _elapsedDays(TrendsPayload p) => p.end.difference(p.start).inDays + 1;

  bool _insufficientForRange(TrendsPayload p, TrendRange r) {
    final need = r == TrendRange.w4 ? 28 : (r == TrendRange.w2 ? 14 : 7);
    return _elapsedDays(p) < need;
  }

  bool _hasAnyValue(TrendsPayload p) =>
      p.seriesDaily.values.expand((e) => e).any((pt) => pt.value > 0);

  List<dynamic> _pickLogs(dynamic prov) {
    try {
      final v = prov.entries;
      if (v is List) return List<dynamic>.from(v);
    } catch (_) {}
    try {
      final v = prov.logs;
      if (v is List) return List<dynamic>.from(v);
    } catch (_) {}
    try {
      final v = prov.items;
      if (v is List) return List<dynamic>.from(v);
    } catch (_) {}
    return <dynamic>[];
  }

  /// Merge the local cache logs into trends
  TrendsPayload _mergeLocalLogsIntoTrends(TrendsPayload data) {
    final prov = context.read<FoodLogProvider>();
    final logs = _pickLogs(prov);
    if (logs.isEmpty) return data;

    DateTime? toDay(dynamic t) {
      if (t == null) return null;
      if (t is DateTime) return DateTime(t.year, t.month, t.day);
      if (t is int) {
        final d = DateTime.fromMillisecondsSinceEpoch(t, isUtc: true).toLocal();
        return DateTime(d.year, d.month, d.day);
      }
      return null;
    }

    double numv(dynamic v) => (v is num) ? v.toDouble() : 0.0;

    final localMap = <DateTime, Map<String, double>>{};
    for (final e in logs) {
      final d = e as dynamic;
      final day = toDay(d.timestamp ?? d.createdAt ?? d.loggedAt);
      if (day == null) continue;
      final key = DateTime(day.year, day.month, day.day);
      final rec = localMap.putIfAbsent(
        key,
        () => {'calories': 0, 'protein_g': 0, 'fiber_g': 0, 'fat_g': 0},
      );
      rec['calories'] = (rec['calories'] ?? 0) + numv(d.calories ?? d.energyKcal);
      rec['protein_g'] = (rec['protein_g'] ?? 0) + numv(d.protein ?? d.proteinG ?? d.protein_g);
      rec['fiber_g']   = (rec['fiber_g'] ?? 0)   + numv(d.fiber ?? d.fiberG ?? d.fiber_g);
      rec['fat_g']     = (rec['fat_g'] ?? 0)     + numv(d.fat ?? d.fatG ?? d.fat_g);
    }

    final start = data.start;
    final len = data.seriesDaily['calories']?.length ?? 0;

    for (int i = 0; i < len; i++) {
      final day = start.add(Duration(days: i));
      final local = localMap[day];
      if (local == null) continue;

      void apply(String key) {
        final list = data.seriesDaily[key];
        if (list == null || i >= list.length) return;
        list[i] = TrendPoint(list[i].day, list[i].value + (local[key] ?? 0));
      }

      apply('calories');
      apply('protein_g');
      apply('fiber_g');
      apply('fat_g');
    }

    return data;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _loadData(bustCache: true),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Nutrition Trends',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),

              Center(
                child: CupertinoSegmentedControl<TrendRange>(
                  children: const {
                    TrendRange.w1: Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Text('1 week')),
                    TrendRange.w2: Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Text('2 weeks')),
                    TrendRange.w4: Padding(padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Text('4 weeks')),
                  },
                  groupValue: _range,
                  onValueChanged: (r) {
                    setState(() => _range = r);
                    _loadData();
                  },
                  selectedColor: Colors.green,
                  borderColor: Colors.green,
                ),
              ),

              const SizedBox(height: 16),

              if (_loading)
                const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
              else if (_data == null)
                const SizedBox(height: 220, child: Center(child: Text('No data')))
              else if (_insufficientForRange(_data!, _range)) ...[
                _InsufficientNotice(range: _range, activeDays: _elapsedDays(_data!)),
                const SizedBox(height: 12),
                const ZeroStatsGrid(),
              ] else ...[
                TrendChartCard(payload: _data!, range: _range),
                const SizedBox(height: 16),
                if (_hasAnyValue(_data!))
                  TrendStatsGrid(payload: _data!, range: _range)
                else
                  const ZeroStatsGrid(),
              ],

              const SizedBox(height: 16),

              if (_data != null) ...[
                const SizedBox(height: 8),
                WeekCalendarCard(
                  initialDate: _selectedDay,
                  onChanged: (d) => setState(() => _selectedDay = d),
                ),
                const SizedBox(height: 12),
                DayFoodLogList(date: _selectedDay),
                const SizedBox(height: 16),
              ],

              const SizedBox(height: 24),
              const AiRecommendationController(),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _InsufficientNotice extends StatelessWidget {
  final TrendRange range;
  final int activeDays;
  const _InsufficientNotice({required this.range, required this.activeDays});

  String _label(TrendRange r) => r == TrendRange.w4 ? '4 weeks' : (r == TrendRange.w2 ? '2 weeks' : '1 week');
  int _need(TrendRange r) => r == TrendRange.w4 ? 28 : (r == TrendRange.w2 ? 14 : 7);

  @override
  Widget build(BuildContext context) {
    final need = _need(range);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(12)),
      child: Text('Not enough days to build ${_label(range)} trend. Have $activeDays day(s), need $need.',
          style: const TextStyle(fontSize: 13)),
    );
  }
}

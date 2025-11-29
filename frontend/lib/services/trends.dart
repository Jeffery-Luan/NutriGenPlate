import 'package:food_science_app/services/food_api_service.dart';
import 'package:food_science_app/providers/food_log_provider.dart'; // for FoodLog model

// 1/2/4 week range
enum TrendRange { w1, w2, w4 }

int daysFor(TrendRange r) => r == TrendRange.w1 ? 7 : (r == TrendRange.w2 ? 14 : 28);

class TrendPoint {
  final DateTime day;
  final double value; // per-day total
  const TrendPoint(this.day, this.value);
}

class TrendsPayload {
  final DateTime start, end;
  final Map<String, double> goalsDaily;                 // keys: calories / protein_g / fiber_g / fat_g
  final Map<String, List<TrendPoint>> seriesDaily;      // daily series
  final List<FoodLog> logs;                             // raw logs (optional)
  const TrendsPayload({
    required this.start,
    required this.end,
    required this.goalsDaily,
    required this.seriesDaily,
    required this.logs,
  });
}

abstract class TrendsRepo {
  Future<TrendsPayload> fetchTrends({
    required TrendRange range,
    required Map<String, double> goals, // MUST come from user profile/settings
  });
}

double _toDouble(dynamic v) => (v is num) ? v.toDouble() : 0.0;

/// Unify the key of User's goal
Map<String, double> normalizeGoals(Map<String, dynamic> g) {
  return {
    'calories': _toDouble(g['calories'] ?? g['kcal'] ?? g['energy'] ?? 0),
    'protein_g': _toDouble(g['protein_g'] ?? g['protein'] ?? 0),
    'fiber_g'  : _toDouble(g['fiber_g']   ?? g['fiber']   ?? 0),
    'fat_g'    : _toDouble(g['fat_g']     ?? g['fat']     ?? 0),
  };
}

/// ---- Firebase/HTTP implementation ----
class TrendsRepoHttp implements TrendsRepo {
  final FoodApiService api;
  TrendsRepoHttp(this.api);

  @override
  Future<TrendsPayload> fetchTrends({
    required TrendRange range,
    required Map<String, double> goals,
  }) async {
    // build local [start, end] range
    final now = DateTime.now();
    final endLocal = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);
    final startLocal = endLocal.subtract(Duration(days: daysFor(range) - 1));

    // fetch logs from backend
    final logs = await api.getFoodLogsByRange(
      fromLocal: startLocal,
      toLocal: endLocal,
    );

    // make day buckets
    final days = daysFor(range);
    final dates = [
      for (int i = 0; i < days; i++)
        DateTime(startLocal.year, startLocal.month, startLocal.day).add(Duration(days: i)),
    ];
    final Map<DateTime, double> kcalByDay = {for (final d in dates) d: 0.0};
    final Map<DateTime, double> proByDay  = {for (final d in dates) d: 0.0};
    final Map<DateTime, double> fibByDay  = {for (final d in dates) d: 0.0};
    final Map<DateTime, double> fatByDay  = {for (final d in dates) d: 0.0};

    DateTime day0(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

    // aggregate per local-day
    for (final FoodLog l in logs) {
      // ensure local day
      final day = day0(l.timestamp);
      if (!kcalByDay.containsKey(day)) continue;

      // If your FoodLog has only the canonical fields, this is enough
      kcalByDay[day] = (kcalByDay[day] ?? 0) + (l.calories);
      proByDay [day] = (proByDay [day] ?? 0) + (l.protein);
      fibByDay [day] = (fibByDay [day] ?? 0) + (l.fiber);
      fatByDay [day] = (fatByDay [day] ?? 0) + (l.fat);
    }

    List<TrendPoint> toSeries(Map<DateTime, double> byDay) =>
        [for (final d in dates) TrendPoint(d, (byDay[d] ?? 0.0))];

    final series = <String, List<TrendPoint>>{
      'calories': toSeries(kcalByDay),
      'protein_g': toSeries(proByDay),
      'fiber_g': toSeries(fibByDay),
      'fat_g': toSeries(fatByDay),
    };

    // Unify key
    final goalsDaily = normalizeGoals(goals);

    return TrendsPayload(
      start: startLocal,
      end: endLocal,
      goalsDaily: goalsDaily,
      seriesDaily: series,
      logs: logs,
    );
  }
}

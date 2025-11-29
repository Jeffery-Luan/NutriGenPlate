import 'package:health/health.dart' as hk;

class AppHealthService {
  final hk.Health _health = hk.Health();

  /// Request HealthKit authorization (only for accessing stable and available data types)
  Future<bool> requestAuthorization() async {
    final types = <hk.HealthDataType>[
      hk.HealthDataType.STEPS,
      hk.HealthDataType.HEART_RATE,
      hk.HealthDataType.WEIGHT,
      hk.HealthDataType.HEIGHT,
    ];
    return _health.requestAuthorization(types);
  }

  /// Read: Today's steps count, most recent heart rate (within 24 hours), 
  /// height/weight (the most recent measurement within 30 days)
  Future<HealthSnapshot> readSnapshot() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);

    int stepsToday = 0;
    double? lastHr;
    double? heightCm;
    double? weightKg;

    // Today's steps (from 0 o'clock today until now)
    final stepsData = await _health.getHealthDataFromTypes(
      types: [hk.HealthDataType.STEPS],
      startTime: startOfDay,
      endTime: now,
    );
    for (final d in stepsData) {
      final v = d.value;
      if (v is hk.NumericHealthValue) {
        stepsToday += v.numericValue.toInt();
      }
    }

    // The most recent heart rate (in the past 24 hours)
    final hrData = await _health.getHealthDataFromTypes(
      types: [hk.HealthDataType.HEART_RATE],
      startTime: now.subtract(const Duration(days: 1)),
      endTime: now,
    );
    hrData.sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
    if (hrData.isNotEmpty) {
      final v = hrData.last.value;
      if (v is hk.NumericHealthValue) lastHr = v.numericValue.toDouble();
    }

    // Recently height (meters -> centimeters)
    final h = await _health.getHealthDataFromTypes(
      types: [hk.HealthDataType.HEIGHT],
      startTime: now.subtract(const Duration(days: 30)),
      endTime: now,
    );
    h.sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
    if (h.isNotEmpty) {
      final v = h.last.value;
      if (v is hk.NumericHealthValue) heightCm = v.numericValue * 100.0;
    }

    // Recently weight(kg)
    final w = await _health.getHealthDataFromTypes(
      types: [hk.HealthDataType.WEIGHT],
      startTime: now.subtract(const Duration(days: 30)),
      endTime: now,
    );
    w.sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
    if (w.isNotEmpty) {
      final v = w.last.value;
      if (v is hk.NumericHealthValue) {
        if (v is hk.NumericHealthValue) weightKg = v.numericValue.toDouble();
      }
    }

    return HealthSnapshot(
      stepsToday: stepsToday,
      lastHeartRate: lastHr,
      heightCm: heightCm,
      weightKg: weightKg,
    );
  }
}

class HealthSnapshot {
  final int stepsToday;
  final double? lastHeartRate;
  final double? heightCm;
  final double? weightKg;

  const HealthSnapshot({
    required this.stepsToday,
    this.lastHeartRate,
    this.heightCm,
    this.weightKg,
  });
}

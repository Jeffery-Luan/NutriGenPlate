import 'package:flutter/material.dart';
import 'package:food_science_app/services/food_api_service.dart';

class DayFoodLogList extends StatefulWidget {
  final DateTime date;
  const DayFoodLogList({super.key, required this.date});

  @override
  State<DayFoodLogList> createState() => _DayFoodLogListState();
}

class _DayFoodLogListState extends State<DayFoodLogList> {
  late final FoodApiService _api;        //Delay initialization 
  bool _loading = false;
  bool _loadInFlight = false;
  List<dynamic> _logs = [];
  Object? _error;

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  // More stable time normalization
  DateTime _normalizeTime(dynamic t) {
    if (t is DateTime) return t.toLocal();
    if (t is num) {
      final v = t.toInt();
      final isMillis = v.abs() >= 1000000000000; // >= 10^12 认为是毫秒
      return DateTime.fromMillisecondsSinceEpoch(isMillis ? v : v * 1000, isUtc: false);
    }
    if (t is String) {
      final parsed = DateTime.tryParse(t);
      if (parsed != null) return parsed.toLocal();
    }
    return DateTime.now();
  }

  T? _try<T>(T Function() f) { try { return f(); } catch (_) { return null; } }
  double _num(dynamic v) => (v is num) ? v.toDouble() : 0.0;

  @override
  void initState() {
    super.initState();
    _api = FoodApiService(); 
    _loadLogs();
  }

  @override
  void didUpdateWidget(covariant DayFoodLogList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isSameDay(widget.date, oldWidget.date)) {
      _loadLogs();
    }
  }

  Future<void> _loadLogs() async {
    if (_loadInFlight) return; // Prevent duplication
    _loadInFlight = true;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final d = widget.date;
      final dayStart = DateTime(d.year, d.month, d.day);
      final dayEnd = dayStart.add(const Duration(days: 1)).subtract(const Duration(milliseconds: 1));

      // Add 24-hour buffer and support for upload/zone drift compatibility
      const cushion = Duration(hours: 24);
      final fetchStart = dayStart.subtract(cushion);
      final fetchEnd = dayEnd.add(cushion);

      final raw = await _api.getFoodLogsByRange(fromLocal: fetchStart, toLocal: fetchEnd);

      final filtered = raw.where((it) {
        final dyn = it as dynamic;
        final ts = _normalizeTime(
          _try(() => dyn.loggedAt) ??
          _try(() => dyn.timestamp) ??
          _try(() => dyn.createdAt),
        );
        final localDay = DateTime(ts.year, ts.month, ts.day);
        return _isSameDay(localDay, dayStart);
      }).toList()
        ..sort((a, b) {
          final ad = a as dynamic;
          final bd = b as dynamic;
          final da = _normalizeTime(
            _try(() => ad.loggedAt) ??
            _try(() => ad.timestamp) ??
            _try(() => ad.createdAt),
          );
          final db = _normalizeTime(
            _try(() => bd.loggedAt) ??
            _try(() => bd.timestamp) ??
            _try(() => bd.createdAt),
          );
          return da.compareTo(db);
        });

      if (!mounted) return;
      setState(() {
        _logs = filtered;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _logs = [];
        _error = e;
      });
    } finally {
      _loadInFlight = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = widget.date;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Food Log – ${d.month}/${d.day}',
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),

            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.wifi_off, size: 18, color: Colors.redAccent),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Could not load data. Please try again later.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                    TextButton(onPressed: _loadLogs, child: const Text('Retry')),
                  ],
                ),
              )
            else if (_logs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No entries for this day', style: TextStyle(color: Colors.black54)),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _logs.length,
                separatorBuilder: (_, __) => const Divider(height: 12),
                itemBuilder: (_, i) {
                  final dyn = _logs[i] as dynamic;

                  final name = (_try(() => dyn.name) ??
                                _try(() => dyn.title) ??
                                _try(() => dyn.foodName) ??
                                'Food item').toString();

                  final ts = _normalizeTime(
                    _try(() => dyn.loggedAt) ??
                    _try(() => dyn.timestamp) ??
                    _try(() => dyn.createdAt),
                  );
                  final hh = ts.hour.toString().padLeft(2, '0');
                  final mm = ts.minute.toString().padLeft(2, '0');

                  final kcal = _num(_try(() => dyn.calories) ?? _try(() => dyn.energyKcal));
                  final proG = _num(_try(() => dyn.protein)  ?? _try(() => dyn.proteinG)  ?? _try(() => dyn.protein_g));
                  final fatG = _num(_try(() => dyn.fat)      ?? _try(() => dyn.fatG)      ?? _try(() => dyn.fat_g));
                  final fibG = _num(_try(() => dyn.fiber)    ?? _try(() => dyn.fiberG)    ?? _try(() => dyn.fiber_g));

                  final parts = <String>[
                    if (kcal > 0) '${kcal.toStringAsFixed(0)} kcal',
                    if (proG > 0) '${proG.toStringAsFixed(0)} g protein',
                    if (fatG > 0) '${fatG.toStringAsFixed(0)} g fat',
                    if (fibG > 0) '${fibG.toStringAsFixed(0)} g fiber',
                  ];

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFEDE9FF),
                      child: Text('$hh:$mm',
                        style: const TextStyle(fontSize: 10, color: Colors.deepPurple)),
                    ),
                    title: Text(name),
                    subtitle: parts.isEmpty ? null : Text(parts.join(' · ')),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

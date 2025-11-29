import 'package:flutter/material.dart';

class WeekCalendarCard extends StatefulWidget {
  final DateTime initialDate;
  final ValueChanged<DateTime>? onChanged;
  final EdgeInsetsGeometry padding;
  final String title;

  WeekCalendarCard({
    super.key,
    DateTime? initialDate,
    this.onChanged,
    this.padding = const EdgeInsets.all(12),
    this.title = 'Food Calendar',
  }) : initialDate = initialDate ?? DateTime.now();

  @override
  State<WeekCalendarCard> createState() => _WeekCalendarCardState();
}

class _WeekCalendarCardState extends State<WeekCalendarCard> {
  late DateTime _selected; // selected specific date
  late DateTime _weekStart;

  DateTime _startOfWeek(DateTime d) {
    final w = d.weekday; // （Mon...Sun）
    return DateTime(d.year, d.month, d.day).subtract(Duration(days: w - 1));
  }

  List<DateTime> _daysOfWeek(DateTime start) => [
    for (int i = 0; i < 7; i++) start.add(Duration(days: i)),
  ];

  String _monthName(int m) => const [
    '',
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][m];

  String get _monthLabel {
    final now = DateTime.now();
    return '${_monthName(now.month)} ${now.year}';
  }

  @override
  void initState() {
    super.initState();
    _selected = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
      widget.initialDate.day,
    );
    _weekStart = _startOfWeek(_selected);
  }

  void _goPrevWeek() {
    setState(() => _weekStart = _weekStart.subtract(const Duration(days: 7)));
  }

  void _goNextWeek() {
    setState(() => _weekStart = _weekStart.add(const Duration(days: 7)));
  }

  void _pick(DateTime d) {
    setState(() => _selected = d);
    widget.onChanged?.call(d);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = _daysOfWeek(_weekStart);
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: Colors.white,
      child: Padding(
        padding: widget.padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // title + Turn the knob button
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 20),
                const SizedBox(width: 8),
                Text(
                  widget.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Prev week',
                  onPressed: _goPrevWeek,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Next week',
                  onPressed: _goNextWeek,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // month
            Text(
              _monthLabel, 
              style: theme.textTheme.titleMedium?.copyWith(
                 fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),

            // one week calendar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (int i = 0; i < 7; i++)
                  _DayChip(
                    weekdayLabel: wd[i],
                    date: days[i],
                    selected: _sameDay(days[i], _selected),
                    onTap: () => _pick(days[i]),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

// one day
class _DayChip extends StatelessWidget {
  final String weekdayLabel; // Mon/Tue...
  final DateTime date;
  final bool selected;
  final VoidCallback onTap;

  const _DayChip({
    required this.weekdayLabel,
    required this.date,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dayNum = date.day.toString();

    final bg = selected ? theme.colorScheme.primary : const Color(0xFFF2F2F7);
    final fg = selected ? Colors.white : theme.colorScheme.onSurface;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 44,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              weekdayLabel,
              style: TextStyle(
                fontSize: 11,
                color: fg.withValues(alpha: 0.8),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              dayNum,
              style: TextStyle(
                fontSize: 18,
                color: fg,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

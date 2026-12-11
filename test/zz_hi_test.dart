import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';

void main() {
  test('month starts 1448-1449', () {
    final seen = <String, DateTime>{};
    var d = DateTime(2026, 6, 1);
    while (d.isBefore(DateTime(2028, 4, 1))) {
      final h = HijriCalendar.fromDate(d);
      if (h.hDay == 1) {
        final key = '${h.hYear}-${h.hMonth}';
        seen.putIfAbsent(key, () => d);
      }
      d = d.add(const Duration(days: 1));
    }
    final keys = seen.keys.toList()
      ..sort((a, b) {
        final ay = int.parse(a.split('-')[0]);
        final by = int.parse(b.split('-')[0]);
        if (ay != by) return ay.compareTo(by);
        return int.parse(a.split('-')[1]).compareTo(int.parse(b.split('-')[1]));
      });
    for (final k in keys) {
      final v = seen[k]!;
      print('UQ $k -> ${v.year}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}');
    }
  });
}

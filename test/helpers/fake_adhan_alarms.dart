import 'package:quran_fi/services/adhan_alarms.dart';

/// منبّهات وهمية للاختبارات: بتسجّل الجدولة والإلغاء بدل ما تنادي القناة
/// الأصلية. [exact] بتتحكم في رد إذن المنبّهات الدقيقة.
class FakeAdhanAlarms extends AdhanAlarms {
  FakeAdhanAlarms({this.exact = true});

  final bool exact;
  final List<int> scheduled = <int>[];
  final List<DateTime> scheduledAt = <DateTime>[];
  final List<String> scheduledResources = <String>[];
  final List<String> scheduledPrayers = <String>[];
  final List<int> cancelled = <int>[];

  @override
  Future<bool> canScheduleExact() async => exact;

  @override
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String rawResource,
    required String prayer,
    String? recording,
  }) async {
    scheduled.add(id);
    scheduledAt.add(at);
    scheduledResources.add(rawResource);
    scheduledPrayers.add(prayer);
    return exact;
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);
}

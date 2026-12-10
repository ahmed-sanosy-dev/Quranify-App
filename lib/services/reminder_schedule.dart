// ignore_for_file: deprecated_member_use
/// سياسة جدولة تذكير الورد (FR-31) بلا أي حزمة إشعارات.
///
/// الحساب هنا نقي ومختبَر: أول موعد تالٍ، وهل يُؤجَّل التذكير الآن. ربط
/// الإشعار المحلي نفسه يجي في طبقة تانية فوق الدالة دي.
class ReminderSchedule {
  const ReminderSchedule._();

  /// أول موعد بعد [now] للساعة والدقيقة المطلوبتين بالتوقيت المحلي.
  ///
  /// لو الوقت الحالي قبل الموعد النهاردة، يرجع النهاردة؛ ولو عدّاه يرجع بكرة.
  static DateTime nextOccurrence({
    required int hour,
    required int minute,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day, hour, minute);
    if (today.isAfter(now)) return today;
    // نضيف يومًا على التاريخ لا على الساعة، حتى لا يتأثر بتغيير التوقيت.
    return DateTime(now.year, now.month, now.day + 1, hour, minute);
  }

  /// التذكير لا يُرسل أبدًا أثناء جلسة إنصات (شرط الـPRD).
  static bool shouldSuppress({required bool isListening}) => isListening;

  /// وقت الانتظار حتى الموعد التالي، للتسليم لجدولة الإشعارات.
  static Duration delayUntilNext({
    required int hour,
    required int minute,
    required DateTime now,
  }) =>
      nextOccurrence(hour: hour, minute: minute, now: now).difference(now);
}

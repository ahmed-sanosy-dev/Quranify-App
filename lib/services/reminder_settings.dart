// ignore_for_file: deprecated_member_use
import 'package:flutter/foundation.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/shared_prefs.dart';

/// إعدادات تذكير الورد (FR-31).
///
/// القرارات المسجّلة (١٠ ديسمبر ٢٠٢٦): الافتراضي ٨ مساءً، ويُغيَّر من الإعدادات،
/// ولا يقطع جلسة إنصات. هذا الملف يحمل الإعداد والحفظ فقط؛ الجدولة الفعلية
/// تُوصَل بمُجدول إشعارات، وشرط عدم قطع الإنصات يُفحص وقت الإرسال لا وقت الحفظ.
class ReminderSettings extends ChangeNotifier {
  ReminderSettings({this.hour = defaultHour, this.minute = defaultMinute});

  static const int defaultHour = 20;
  static const int defaultMinute = 0;

  int hour;
  int minute;
  bool enabled = false;

  /// نص الوقت بصيغة ١٢ ساعة بالعربية: «٨:٠٠ م».
  String get label {
    final isPm = hour >= 12;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    return '${arabicDigits(h12)}:${arabicDigits(mm)} ${isPm ? 'م' : 'ص'}';
  }

  Future<void> load() async {
    final saved = await SharedPrefs.getReminder();
    if (saved != null) {
      hour = saved.hour;
      minute = saved.minute;
      enabled = saved.enabled;
      notifyListeners();
    }
  }

  Future<void> setEnabled(bool value) async {
    enabled = value;
    notifyListeners();
    await _save();
  }

  Future<void> setTime({required int hour, required int minute}) async {
    this.hour = hour;
    this.minute = minute;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    await SharedPrefs.setReminder(
      hour: hour,
      minute: minute,
      enabled: enabled,
    );
  }
}

// الأصوات المرخّصة بـCC BY بتلزمنا نكتب الإسناد جوه التطبيق.
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/adhan_credits.dart';
import 'package:quran_fi/services/prayer_times.dart';

void main() {
  test('كل صوت أذان في القائمة ليه ملف في res/raw ولِيه إسناد', () {
    final adhan = PrayerSound.values.where((s) => s.adhan).toList();
    expect(adhan.length, 4);
    final raw = Directory('android/app/src/main/res/raw');
    final files = raw
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last.split('.').first)
        .toSet();
    for (final sound in adhan) {
      expect(files, contains(sound.resource),
          reason: 'ملف ${sound.resource} ناقص من res/raw ⇒ صمت');
    }
    expect(kAdhanCredits.length, adhan.length,
        reason: 'كل صوت مسجّل من بره لازم سطر إسناد');
    for (final credit in kAdhanCredits) {
      expect(credit.url, startsWith('https://creativecommons.org/'));
      expect(credit.body, isNotEmpty);
    }
  });

  test('الافتراضي أذان مكة، والاحتياطي أذان مكة كمان', () {
    expect(PrayerSound.values.first, PrayerSound.makkah);
    // عيب ١٢ ديسمبر ٢٠٢٦: كان الاحتياطي نغمة (`soft`)، فأول تفعيل للأذان على
    // تثبيت نضيف كان بيسمّع نغمة. الاحتياطي بقى أذان مسجّل وإسناده موجود.
    expect(PrayerSound.fallback, PrayerSound.makkah);
    expect(PrayerSound.fallback.adhan, isTrue,
        reason: 'الاحتياطي لازم يكون أذان مسجّل، وإسناده متغطي في الاختبار الأول');
  });
}

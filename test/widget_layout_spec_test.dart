// ودجت المواقيت: الشكل اللي المواصفة بتطلبه، مش نسخة مختصرة.
//
// ١٥ ديسمبر ٢٠٢٦: الودجت على الـlauncher كان خمس خانات وسطر بطل عريان —
// ناقص الشروق، وعنوان «الصلاة القادمة»، و«متبقي للأذان»، وعلامة «ترتيل ✦»،
// وشريط التقدّم. والمقاس: الـlauncher بيدي ٧١٣×٥٨٥px (≈١.٢٢:١) مش ٢٨٨×١٥٢
// (≈١.٩:١)، فالتخطيط لازم يتوزّع على أي ارتفاع ومفيش ١٥٢dp ثابتة فيه.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final layout =
      File('android/app/src/main/res/layout/tarteel_prayer_widget.xml')
          .readAsStringSync();
  final provider = File(
          'android/app/src/main/kotlin/com/tarteel/app/TarteelPrayerWidgetProvider.kt')
      .readAsStringSync();
  final payload =
      File('lib/services/widget_prayer_payload.dart').readAsStringSync();

  test('ست خانات: الشروق بين الفجر والظهر', () {
    for (final key in <String>[
      'fajr',
      'sunrise',
      'dhuhr',
      'asr',
      'maghrib',
      'isha',
    ]) {
      expect(layout.contains('prayer_slot_$key'), isTrue, reason: key);
      expect(provider.contains('"$key"'), isTrue, reason: key);
    }
    // الترتيب في التخطيط = ترتيب RTL على الشاشة.
    final order = <String>['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha']
        .map((k) => layout.indexOf('prayer_slot_$k'))
        .toList();
    final sorted = List<int>.from(order)..sort();
    expect(order, sorted,
        reason: 'الترتيب لازم يكون فجر · شروق · ظهر · عصر · مغرب · عشاء');
  });

  test('الشروق مش صلاة: مش داخل في «الصلاة القادمة» ولا في التظليل', () {
    // حساب الصلاة الجاية من PrayerName.values بس (الخمسة).
    expect(payload.contains('nextAfter'), isTrue);
    expect(payload.contains('PrayerName.values'), isTrue);
    // التظليل بيقارن باسم الصلاة الجاية، والشروق مش اسم صلاة.
    expect(provider.contains('prayer_sunrise'), isTrue);
  });

  test('العناصر الناقصة موجودة: عنوان البطل، سطر المتبقي، علامة ترتيل، الشريط',
      () {
    expect(layout.contains('prayer_widget_next_label'), isTrue);
    expect(layout.contains('الصلاة القادمة'), isTrue);
    expect(layout.contains('prayer_widget_remaining_label'), isTrue);
    expect(layout.contains('متبقي للأذان'), isTrue);
    expect(layout.contains('prayer_widget_mark'), isTrue);
    expect(layout.contains('ترتيل ✦'), isTrue);
    expect(layout.contains('prayer_widget_progress'), isTrue);
    expect(provider.contains('setProgressBar(R.id.prayer_widget_progress'),
        isTrue);
    // الشريط بيتعبّى من اليمين.
    expect(layout.contains('android:layoutDirection="rtl"'), isTrue);
  });

  test('مفيش ١٥٢dp ثابتة: الارتفاع بيتوزّع، والشريط ملزوق في الآخر', () {
    expect(layout.contains('152dp'), isFalse);
    // الفراغات هي اللي بتاخد الزيادة.
    expect(
        RegExp(r'layout_height="0dp"\s*\n\s*android:layout_weight="[123]"')
            .hasMatch(layout),
        isTrue);
    // مفيش ارتفاع ثابت غير شريط التقدّم (٣dp).
    final fixed = RegExp(r'android:layout_height="(\d+)dp"')
        .allMatches(layout)
        .map((m) => m.group(1))
        .toSet();
    expect(fixed, <String>{'0', '3'},
        reason: 'العناصر بارتفاعها الطبيعي، والمساحة الزيادة للفراغات');
  });

  test('الودجت بيقلب على بيانات بكرة لما اليوم يتغيّر', () {
    // ١٦ ديسمبر ٢٠٢٦: الودجت كان بيقعد على بيانات امبارح ويخفي العدّاد لحد ما
    // حد يفتح التطبيق (`prayer data not usable day=… today=…`).
    expect(provider.contains('KEY_PREFIX_TOMORROW'), isTrue);
    expect(provider.contains('tomorrowDay == today'), isTrue,
        reason: 'بيقرا بكرة لما بيانات النهارده تبقى قديمة');
    expect(provider.contains('prefs.getLong(prefix + KEY_NEXT_AT'), isTrue);
  });

  test('نسبة التقدّم بتتحسب بين آخر صلاة والصلاة الجاية، ومفيش نسبة مخترعة',
      () {
    expect(provider.contains('private fun progressPercent'), isTrue);
    expect(provider.contains('previous <= 0L || nextAt <= previous'), isTrue);
    expect(provider.contains('coerceIn(0, 100)'), isTrue);
  });
}

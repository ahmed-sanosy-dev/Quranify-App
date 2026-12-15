// عدّاد الودجت بالكلام، وبيتحسب من وقت الصلاة — مش رقم مخزّن.
//
// ١٥ ديسمبر ٢٠٢٦: الودجت كان بيرسم `Chronometer` بصيغة «باقي 8:29:16» —
// أرقام لاتينية وشكل ساعة، والاتنين ممنوعين. القرار: كلام بأرقام عربية-هندية
// («ساعة و٥٩ دقيقة»)، نبضة كل دقيقة غير دقيقة عن قصد، ولو الرقم مش مضمون
// بيتشال بدل ما يتكتب غلط.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  final provider = _read(
      'android/app/src/main/kotlin/com/tarteel/app/TarteelPrayerWidgetProvider.kt');
  final words = _read(
      'android/app/src/main/kotlin/com/tarteel/app/PrayerCountdownWords.kt');
  final layout =
      _read('android/app/src/main/res/layout/tarteel_prayer_widget.xml');

  test('الودجت ما بيرسمش عدّاد بشكل ساعة', () {
    expect(provider.contains('setChronometer'), isFalse,
        reason: 'Chronometer بيرسم H:MM:SS بأرقام لاتينية');
    expect(layout.contains('<Chronometer'), isFalse);
    expect(layout.contains('prayer_widget_countdown'), isTrue);
  });

  test('العدّاد كلام: ساعة ودقايق، ومفيش شكل ساعة', () {
    expect(provider.contains('PrayerCountdownWords.words'), isTrue);
    // الصيغ اللي القرار سمّاها.
    expect(words.contains('"ساعة"'), isTrue);
    expect(words.contains('"دقيقة"'), isTrue);
    expect(words.contains('" و"'), isTrue,
        reason: 'الوصل بين الساعات والدقايق');
    expect(words.contains('arabicDigits'), isTrue,
        reason: 'الأرقام عربية-هندية');
    // مفيش أي صيغة `%d:%d`.
    expect(RegExp(r'"\s*%').hasMatch(words), isFalse);
  });

  test('الرقم بيتحسب من وقت الصلاة، وبيتشال لو مش مضمون', () {
    expect(provider.contains('val remaining = nextAt - now'), isTrue,
        reason: 'الحساب من وقت الصلاة في كل رسمة، مش رقم مخزّن بيتناقص');
    expect(provider.contains('val upcoming = fresh && nextAt > now'), isTrue,
        reason: 'بيانات يوم تاني أو وقت عدّى ⇒ مفيش عدّاد');
    expect(provider.contains('words.isEmpty'), isTrue);
    expect(provider.contains('View.GONE'), isTrue);
  });

  test('النبضة غير دقيقة، وبتشتغل مع أول ودجت وتقف مع آخر واحد', () {
    expect(provider.contains('setInexactRepeating'), isTrue,
        reason: 'المنبّهات الدقيقة محجوزة للأذان نفسه');
    expect(provider.contains('setExact'), isFalse,
        reason: 'مفيش منبّه دقيق لعدّاد');
    expect(provider.contains('override fun onEnabled'), isTrue);
    expect(provider.contains('WidgetTicker.start(context)'), isTrue);
    expect(provider.contains('override fun onDisabled'), isTrue);
    expect(provider.contains('WidgetTicker.stop(context)'), isTrue);
    expect(provider.contains('ids.isEmpty()'), isTrue,
        reason: 'لو مفيش ودجت متركّب النبضة تتقفل');
  });

  test('كل خانة بتاخد نصها الجاهز ١٢ ساعة بـص/م', () {
    expect(provider.contains('KEY_TIME_LABEL_PREFIX'), isTrue);
    expect(provider.contains('KEY_NEXT_LABEL'), isTrue);
    expect(provider.contains('if (hour24 >= 12) "م" else "ص"'), isTrue,
        reason: 'الصيغة الاحتياطية كمان ١٢ ساعة بـص/م');
    expect(provider.contains('HOUR_OF_DAY))\n'), isFalse,
        reason: 'مفيش ساعة ٢٤ ساعة في الخانات');
  });
}

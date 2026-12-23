import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// جسر ودجت بيعدّ نداءات إعادة الرسم بدل ما يكلّم الـnative.
class _CountingBridge extends HomeWidgetBridge {
  int calls = 0;

  @override
  Future<bool> refreshWidgets() async {
    calls++;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // عيب ٢٣ ديسمبر ٢٠٢٦ (مقاس على المحاكي): `init()` كان بيتنادى من `build()`
  // بتاع الجذر، و`notifyListeners()` جوّاه بيعيد بناء الجذر — حلقة مفرغة
  // ٤٤٨ نداء `refreshWidgets` في ٢٤ ثانية. الخيط الرئيسي فضل مشغول، فالدوسة
  // استنت ٥ ثواني، والنظام عمل ANR وقفل الشاشة.
  test('init() بيتنفّذ مرة واحدة مهما اتنادى', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final bridge = _CountingBridge();
    final provider = ThemeProvider(widgetBridge: bridge);
    var notified = 0;
    provider.addListener(() => notified++);

    await provider.init();
    await provider.init();
    await provider.init();

    expect(bridge.calls, 1,
        reason: 'النداء التاني والتالت مش المفروض يعيدوا رسم الودجت');
    expect(notified, 0,
        reason: 'الثيم المحفوظ = الحالي، فمفيش تغيير يستاهل إشعار');
  });

  test('تغيير الثيم لسه بيحفظ ويطلب إعادة رسم الودجت', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final bridge = _CountingBridge();
    final provider = ThemeProvider(widgetBridge: bridge);
    await provider.init();

    await provider.selectTheme('abbasid');

    expect(provider.spec.id, 'abbasid');
    expect(bridge.calls, 2, reason: 'واحد من init وواحد من تغيير الثيم');
  });

  test('الجذر مابيناديش init من build', () {
    final source = File('lib/main.dart').readAsStringSync();
    expect(source.contains('Provider.of<ThemeProvider>(context).init()'), isFalse,
        reason: 'النداء من build هو الحلقة نفسها');
    expect(source.contains('ThemeProvider()..init()'), isTrue,
        reason: 'التهيئة مرة واحدة وقت إنشاء المزوّد');
  });
}

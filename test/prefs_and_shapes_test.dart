import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('FR-36 مفاتيح التخزين', () {
    test('موضع الاستماع يُحفظ ويُقرأ ويُحذف', () async {
      expect(await SharedPrefs.getSurahPosition(18), 0);
      await SharedPrefs.setSurahPosition(18, 95000);
      expect(await SharedPrefs.getSurahPosition(18), 95000);
      await SharedPrefs.clearSurahPosition(18);
      expect(await SharedPrefs.getSurahPosition(18), 0);
    });

    test('موضع كل سورة مستقل عن غيره', () async {
      await SharedPrefs.setSurahPosition(1, 1000);
      await SharedPrefs.setSurahPosition(2, 2000);
      expect(await SharedPrefs.getSurahPosition(1), 1000);
      expect(await SharedPrefs.getSurahPosition(2), 2000);
    });

    test('الموافقة على صوت الطبيعة تبدأ مرفوضة ثم تُحفظ', () async {
      expect(await SharedPrefs.getSoundConsent(), isFalse);
      await SharedPrefs.setSoundConsent(true);
      expect(await SharedPrefs.getSoundConsent(), isTrue);
    });

    test('شكل القائمة والمشغّل يُحفظان كأسماء تعداد', () async {
      await SharedPrefs.setSurahListShape(SurahListShape.grid.name);
      await SharedPrefs.setPlayerShape(PlayerShape.minimal.name);
      expect(await SharedPrefs.getSurahListShape(), 'grid');
      expect(await SharedPrefs.getPlayerShape(), 'minimal');
    });
  });

  group('أشكال الشاشات', () {
    test('الافتراضي هو الشكل الحالي', () async {
      final provider = ViewShapeProvider();
      await provider.load();
      expect(provider.listShape, SurahListShape.current);
      expect(provider.playerShape, PlayerShape.current);
    });

    test('قيمة محفوظة غير معروفة ترجع للشكل الحالي', () {
      expect(surahListShapeFromName('لا-شيء'), SurahListShape.current);
      expect(surahListShapeFromName(null), SurahListShape.current);
      expect(playerShapeFromName('nope'), PlayerShape.current);
    });

    test('تغيير الشكل يخطر المستمعين ويُحفظ', () async {
      final provider = ViewShapeProvider();
      int notifications = 0;
      provider.addListener(() => notifications++);

      await provider.setListShape(SurahListShape.flat);
      await provider.setPlayerShape(PlayerShape.floating);

      expect(notifications, 2);
      expect(provider.listShape, SurahListShape.flat);
      expect(await SharedPrefs.getSurahListShape(), 'flat');

      // نفس الشكل مرة أخرى لا يُخطر ولا يُعيد الكتابة.
      await provider.setListShape(SurahListShape.flat);
      expect(notifications, 2);
    });

    test('الشكل المحفوظ يُقرأ عند الإقلاع', () async {
      await SharedPrefs.setSurahListShape(SurahListShape.cards.name);
      await SharedPrefs.setPlayerShape(PlayerShape.fullCover.name);
      final provider = ViewShapeProvider();
      await provider.load();
      expect(provider.listShape, SurahListShape.cards);
      expect(provider.playerShape, PlayerShape.fullCover);
    });
  });
}

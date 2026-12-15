// قاعدة صف الإعدادات الواحدة (قرار المراجعة ١٥ ديسمبر ٢٠٢٦):
// أيقونة ١٧dp في البداية جنب العنوان · العنوان · وفي الآخر واحدة من تلاتة:
// قيمة وسهم، أو سهم لوحده، أو مفتاح لوحده. ممنوع أيقونة في مكان السهم، وممنوع
// صف من غير أي حاجة في آخره.
//
// السبب: في نفس الصفحة كان الصف بينتهي بسهم مرة، وبأيقونة مرة، وبمفتاح مرة،
// والأيقونة كانت في البداية في قسم وفي الآخر في قسم تاني.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  final settings = _read('lib/pages/settings_page.dart');
  final times = _read('lib/pages/prayer_times_page.dart');

  test('مفيش صف بينتهي بأيقونة بدل السهم', () {
    // الصيغة القديمة: child: const Icon(...) — أيقونة في مكان السهم.
    final iconAsTrailing = RegExp(r'child:\s*const Icon\(');
    expect(iconAsTrailing.hasMatch(settings), isFalse,
        reason: 'الأيقونة بتروح للبداية (icon:) والسهم في الآخر');
  });

  test('كل صف إعدادات عنده أيقونة بداية', () {
    final tiles =
        RegExp(r'settingsTile\(\s*context').allMatches(settings).length;
    final withIcon = RegExp(r'icon:\s*Icons\.').allMatches(settings).length;
    expect(tiles, greaterThan(0));
    expect(withIcon, greaterThanOrEqualTo(tiles),
        reason: 'كل settingsTile لازم ياخد icon: (بما فيها صفوف القيمة)');
  });

  test('صفوف المواقيت الفرعية بنفس القاعدة', () {
    final rows = RegExp(r'_SettingRow\(').allMatches(times).length;
    final withIcon = RegExp(r'icon:\s*Icons\.').allMatches(times).length;
    expect(rows, greaterThan(0));
    expect(withIcon, greaterThanOrEqualTo(rows - 1),
        reason: 'الموقع وطريقة الحساب ووقت العصر وشاشة الأذان كلهم بأيقونة');
  });

  test('مفيش صف بينتهي بقيمة لوحدها من غير سهم', () {
    // settingsTile اللي child بتاعه Text = قيمة بلا سهم.
    final valueNoChevron = RegExp(r'settingsTile\([^)]*child:\s*Text\(');
    expect(valueNoChevron.hasMatch(settings), isFalse,
        reason: 'القيمة بتيجي مع سهم من settingsValueRow');
  });

  test('الأيقونة ١٧dp في كل مكان', () {
    expect(settings.contains('size: 17'), isTrue);
    expect(times.contains('size: 17'), isTrue);
  });
}

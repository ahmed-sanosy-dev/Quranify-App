import 'package:flutter/material.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/themes/app_themes.dart';

/// الثيم المختار، محفوظ في التفضيلات.
///
/// ١٥ ديسمبر ٢٠٢٦: بقى فيه أكتر من ثيم يختاره المستخدم (قرار أحمد)، والاختيار
/// بيتحفظ بمعرّف الثيم. `isDarkMode` و`toggleTheme` باقيين للتوافق مع الشاشات
/// والاختبارات القديمة، وبيروحوا بين الثيم الليلي والنهاري.
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({HomeWidgetBridge? widgetBridge})
      : _widgetBridge = widgetBridge ?? HomeWidgetBridge();

  final HomeWidgetBridge _widgetBridge;

  TarteelThemeSpec _spec = kDefaultTarteelTheme;

  TarteelThemeSpec get spec => _spec;

  Future<void> init() async {
    final id = await SharedPrefs.getThemeId();
    _spec = tarteelThemeById(id);
    notifyListeners();
    await _pushToWidget();
  }

  ThemeData get themeData => _spec.themeData;

  bool get isDarkMode => _spec.isDark;

  /// يختار ثيم ويحفظه. نفس الثيم = مفيش إعادة بناء.
  Future<void> selectTheme(String id) async {
    final next = tarteelThemeById(id);
    if (next.id == _spec.id) return;
    _spec = next;
    notifyListeners();
    await SharedPrefs.setThemeId(next.id);
    await _pushToWidget();
  }

  /// تبديل سريع بين الليلي والنهاري (الشاشات القديمة).
  void toggleTheme() {
    selectTheme(_spec.isDark ? kDayTheme.id : kNightTheme.id);
  }

  /// ودجت الشاشة الرئيسية بيتبع الثيم المختار. لو القناة مش موجودة (اختبار أو
  /// منصة تانية) النداء بيرجع false بهدوء من غير ما يوقف الاختيار.
  Future<void> _pushToWidget() async {
    final palette = _spec.palette;
    await _widgetBridge.applyTheme(
      themeId: _spec.id,
      surface: palette.surface.toARGB32(),
      text: palette.text.toARGB32(),
      secondaryText: palette.secondaryText.toARGB32(),
      accent: palette.accent.toARGB32(),
    );
  }
}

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

  /// `true` بعد أول نداء لـ[init]. النداء التاني مابيعملش حاجة.
  ///
  /// عيب (٢٣ ديسمبر ٢٠٢٦، مقاس على المحاكي): `init()` كان بيتنادى من `build()`
  /// بتاع الجذر. `notifyListeners()` جوّاه كان بيعيد بناء الجذر، اللي بينادي
  /// `init()` تاني — حلقة مفرغة بتلف بسرعة القناة (٤٤٨ نداء `refreshWidgets`
  /// في ٢٤ ثانية ≈ ١٩/ث). الحلقة دي كانت بتخلي الخيط الرئيسي مشغول على طول:
  /// الدوسة بتستنى أكتر من ٥ ثواني، فالنظام بيعمل ANR على إدخال اللمس
  /// («Input dispatching timed out») ويقفل الشاشة — والتطبيق بيرجع للهوم.
  bool _initStarted = false;

  Future<void> init() async {
    if (_initStarted) return;
    _initStarted = true;
    final id = await SharedPrefs.getThemeId();
    final next = tarteelThemeById(id);
    // نفس الثيم المحفوظ = مفيش إعادة بناء. الإشعار وقت التغيّر بس.
    if (next.id != _spec.id) {
      _spec = next;
      notifyListeners();
    }
    await _widgetBridge.refreshWidgets();
  }

  ThemeData get themeData => _spec.themeData;

  bool get isDarkMode => _spec.isDark;

  /// يختار ثيم ويحفظه. نفس الثيم = مفيش إعادة بناء.
  Future<void> selectTheme(String id) async {
    final next = tarteelThemeById(id);
    if (next.id == _spec.id) return;
    _spec = next;
    notifyListeners();
    await _persistAndRefreshWidgets(next.id);
  }

  /// تبديل سريع بين الليلي والنهاري (الشاشات القديمة).
  void toggleTheme() {
    selectTheme(_spec.isDark ? kDayTheme.id : kNightTheme.id);
  }

  /// حفظ الثيم وتحديث الودجتات في مسار واحد.
  ///
  /// ١٥ ديسمبر ٢٠٢٦: الحفظ والودجت كانوا مسارين منفصلين (الحفظ في التفضيلات،
  /// والألوان بتبعت على قناة منفصلة)، والقناة لما تسقط الودجت بيفضل على ثيم
  /// واحد. دلوقتي: نحفظ المعرّف، وبعدين نطلب إعادة رسم كل الودجتات — والودجت
  /// بيقرا نفس المعرّف المحفوظ وقت الرسم.
  Future<void> _persistAndRefreshWidgets(String id) async {
    await SharedPrefs.setThemeId(id);
    await _widgetBridge.refreshWidgets();
  }
}

import 'package:flutter/material.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// حركة الانتقال المعتمدة: تلاشي بسيط بمدة 240ms وبدون ارتداد.
class TarteelFadeTransitionsBuilder extends PageTransitionsBuilder {
  const TarteelFadeTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: TarteelTokens.motionCurve,
      ),
      child: child,
    );
  }
}

/// يبني ثيم ترتيل من لوحة اتجاه واحد.
///
/// كل قيمة لون أو خط تُقرأ من [TarteelTokens]، ولا تُكتب قيمة مباشرة هنا.
ThemeData buildTarteelTheme({
  required TarteelPalette palette,
  required Brightness brightness,
}) {
  final ColorScheme colorScheme = ColorScheme(
    brightness: brightness,
    primary: palette.accent,
    // on.accent من جدول التوكنز: النص/الأيقونة فوق التمييز المصمت، ومختلف
    // لكل ثيم (مش ثابت واحد).
    onPrimary: palette.onAccentColor,
    secondary: palette.surface,
    onSecondary: palette.text,
    // الاتجاه البصري لا يحدد لون تنبيه؛ القيمة في danger معتمدة من المالك.
    error: palette.danger,
    onError: palette.background,
    surface: palette.background,
    onSurface: palette.text,
    // ١٧ ديسمبر ٢٠٢٦: الدورين دول كانوا **مستخدمين في الواجهة ومش معرَّفين**
    // هنا، فكانوا بيرجعوا لقيم Flutter الافتراضية — لون برّه الهوية بلا ما حد
    // ياخد باله. `surfaceContainerHighest` كان بيخلّي بانر إذن الإشعارات
    // بخلفية رمادية بنفسجية مش من اللوحة.
    surfaceContainerHighest: palette.raised,
    inversePrimary: palette.secondaryText,
    outline: palette.secondaryText,
    outlineVariant: palette.secondaryText.withValues(alpha: 0.24),
    shadow: palette.text.withValues(alpha: TarteelTokens.shadowOpacity),
  );

  // منتقي الوقت: ألوان صريحة من اللوحة.
  // سبب الإصلاح (١٠ ديسمبر ٢٠٢٦): onPrimary يساوي accent في هذا الثيم، فخانة
  // الساعة المحددة كانت تُرسم بلون واحد بلا أرقام ظاهرة.
  final TimePickerThemeData timePickerTheme = TimePickerThemeData(
    backgroundColor: palette.background,
    // الخانة النشطة (المحددة) لها خلفية مختلفة عن الخانة الخاملة، والفرق من
    // لوحة الاتجاه: accent للنشطة وsurface للخاملة، والنص يتبع الخلفية.
    // سبب الإصلاح (١٠ ديسمبر ٢٠٢٦): الخانتان كانتا بنفس الخلفية بالحرف، فلم
    // يكن هناك ما يدل على الخانة الشغالة غير عقرب القرص.
    hourMinuteColor: WidgetStateColor.resolveWith(
      (Set<WidgetState> states) => states.contains(WidgetState.selected)
          ? palette.accent
          : palette.surface,
    ),
    hourMinuteTextColor: WidgetStateColor.resolveWith(
      (Set<WidgetState> states) => states.contains(WidgetState.selected)
          ? palette.background
          : palette.text,
    ),
    dayPeriodColor: palette.surface,
    dayPeriodTextColor: palette.text,
    dayPeriodBorderSide: BorderSide(color: palette.secondaryText, width: 1),
    dialBackgroundColor: palette.background,
    dialHandColor: palette.accent,
    dialTextColor: palette.text,
    entryModeIconColor: palette.text,
    helpTextStyle: TextStyle(
      fontFamily: TarteelTokens.bodyFontFamily,
      color: palette.text,
      fontSize: 15,
      fontWeight: FontWeight.w600,
    ),
    cancelButtonStyle: TextButton.styleFrom(foregroundColor: palette.accent),
    confirmButtonStyle: TextButton.styleFrom(foregroundColor: palette.accent),
  );

  TextStyle heading(double size, FontWeight weight) => TextStyle(
        fontFamily: TarteelTokens.headingFontFamily,
        fontSize: size,
        fontWeight: weight,
        color: palette.text,
        height: 1.35,
      );

  final TextTheme base = ThemeData(brightness: brightness).textTheme;
  final TextTheme bodyTextTheme = base.apply(
    fontFamily: TarteelTokens.bodyFontFamily,
    bodyColor: palette.text,
    displayColor: palette.text,
  );

  final TextTheme textTheme = bodyTextTheme.copyWith(
    displayLarge: heading(34, FontWeight.w700),
    displayMedium: heading(30, FontWeight.w700),
    displaySmall: heading(26, FontWeight.w600),
    headlineLarge: heading(24, FontWeight.w700),
    headlineMedium: heading(22, FontWeight.w600),
    headlineSmall: heading(20, FontWeight.w600),
    titleLarge: heading(19, FontWeight.w600),
    titleMedium: heading(17, FontWeight.w500),
    titleSmall: heading(15, FontWeight.w500),
    bodyLarge: bodyTextTheme.bodyLarge?.copyWith(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 16,
      color: palette.text,
      height: 1.6,
    ),
    bodyMedium: bodyTextTheme.bodyMedium?.copyWith(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 14,
      color: palette.text,
      height: 1.6,
    ),
    bodySmall: bodyTextTheme.bodySmall?.copyWith(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 12,
      color: palette.secondaryText,
      height: 1.5,
    ),
    labelLarge: bodyTextTheme.labelLarge?.copyWith(
      fontFamily: TarteelTokens.bodyFontFamily,
      fontSize: 14,
      fontWeight: FontWeight.w500,
      color: palette.text,
    ),
  );

  // سبب الإصلاح (١٠ ديسمبر ٢٠٢٦): onPrimary = accent في هذا الثيم، فكان نص
  // الأزرار الممتلئة بلون التمييز على خلفية بلون التمييز — غير مقروء. النص
  // هنا لون السطح (الخلفية) لأن الزر نفسه بلون التمييز.
  final FilledButtonThemeData filledButtonTheme = FilledButtonThemeData(
    style: FilledButton.styleFrom(
      // on.accent لكل ثيم، مش لون خلفية ثابت.
      foregroundColor: palette.onAccentColor,
      backgroundColor: palette.accent,
    ),
  );

  return ThemeData(
    // اللوحة نفسها متاحة للشاشات عبر `context.tarteelPalette`، فتبديل الثيم
    // بيغيّر كل الألوان من مكان واحد.
    extensions: <ThemeExtension<dynamic>>[TarteelPaletteExtension(palette)],
    timePickerTheme: timePickerTheme,
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.background,
    canvasColor: palette.background,
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    textTheme: textTheme,
    filledButtonTheme: filledButtonTheme,
    // سبب الإصلاح (١٠ ديسمبر ٢٠٢٦): زر «تذكير جديد» كان بيطلع بظل مصمت خلفه،
    // لأن ظل الـFAB الافتراضي (elevation 6) هو الظل الوحيد في تطبيق مسطح
    // بالكامل. الزر بقى مسطحًا مثل باقي الأزرار والكروت، وبنفس ألوان الثيم.
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.accent,
      foregroundColor: palette.background,
      elevation: 0,
      focusElevation: 0,
      hoverElevation: 0,
      highlightElevation: 0,
      disabledElevation: 0,
    ),
    iconTheme: IconThemeData(color: palette.text),
    primaryIconTheme: IconThemeData(color: palette.accent),
    appBarTheme: AppBarTheme(
      backgroundColor: palette.background,
      foregroundColor: palette.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: heading(22, FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: palette.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: colorScheme.shadow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: palette.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(TarteelTokens.radiusLg),
        ),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: palette.secondaryText.withValues(alpha: 0.24),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.accent,
      linearTrackColor: palette.surface,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: palette.accent),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.background,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
        ),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: TarteelFadeTransitionsBuilder(),
        TargetPlatform.iOS: TarteelFadeTransitionsBuilder(),
        TargetPlatform.macOS: TarteelFadeTransitionsBuilder(),
        TargetPlatform.windows: TarteelFadeTransitionsBuilder(),
        TargetPlatform.linux: TarteelFadeTransitionsBuilder(),
        TargetPlatform.fuchsia: TarteelFadeTransitionsBuilder(),
      },
    ),
  );
}

/// توكن التراكب الواحد اللي كل الفواصل والحاويات بتشتق منه.
///
/// **المشكلة اللي اتولد منها (١٦ ديسمبر ٢٠٢٦):** الفواصل والحدود كانت أبيض
/// بشفافية في الثيمات الأربعة، وده افتراض خلفية غامقة. على «ورق المصحف»
/// (خلفية فاتحة) الأبيض الشفاف مش بيتشاف خالص: بطاقات المجموعات بقت من غير
/// حدود، وصفوف القوائم من غير فواصل، والاختيار بقى كتلة واحدة.
///
/// **الحل:** توكن واحد `overlayInk` — أبيض على الثيمات الغامقة وحبر
/// `#16211D` على الفاتح — و`hair` و`chip` بيتولدوا منه بنفس الشفافيات
/// (٧٪ و٤٪). مش تجاوز لكل ثيم على حدة، فثيم خامس مستحيل يرجّع العيب.
extension TarteelOverlay on BuildContext {
  /// لون التراكب الأساسي: أبيض على الغامق، حبر على الفاتح.
  Color get overlayInk => Theme.of(this).brightness == Brightness.dark
      ? const Color(0xFFFFFFFF)
      : const Color(0xFF16211D);

  /// حد/فاصل رفيع — ٧٪ من `overlayInk`.
  Color get hair => overlayInk.withValues(alpha: 0.07);

  /// طبقة جوّه حاوية — ٤٪ من `overlayInk`.
  Color get chip => overlayInk.withValues(alpha: 0.04);
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/tarteel_shadow.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// هوية التبويب — مش شكله.
///
/// ١٦ ديسمبر ٢٠٢٦: اختبارات الشريط كانت بتتأكد من **الأيقونة**
/// (`find.byIcon(Icons.access_time)`)، فأي تغيير في العيلة البصرية بيكسّرها،
/// وكانت بتفشل لما الشكل يتغيّر والتبويب ما يتغيّرش. الهوية هي التبويب نفسه:
/// وجوده، ترتيبه، وإنه بيتنقّل. الشكل بيتغيّر من غير ما الاختبار يتحرّك.
/// ١٧ ديسمبر ٢٠٢٦: المفضلة رجعت تبويب أول (index 0) بقرار أحمد — كانت
/// اتشالت في `7238a26` وبقت مفتاح جوه المصحف. الترتيب بقى ٥، وكل مقارنة
/// `pageIndex ==` في `main.dart` اتزحزحت معاه.
enum TarteelTab { favorites, mushaf, prayerTimes, qibla, settings }

/// تبويب واحد في الشريط السفلي.
class TarteelNavItem {
  const TarteelNavItem({
    required this.tab,
    required this.icon,
    required this.label,
  });

  /// الهوية الثابتة — بتفضل لما الأيقونة والاسم يتغيّروا.
  final TarteelTab tab;

  final IconData icon;

  /// الاسم اللي بيظهر جوه الحبّة للتبويب المختار، وبيتقري لقارئ الشاشة دايمًا.
  final String label;

  /// مفتاح الاختبار: التبويب بهويته، مش بشكله.
  Key get key => ValueKey<String>('tarteel-nav-tab-${tab.name}');
}

/// هندسة الشريط كأرقام تُحسب، مش أرقام مكتوبة في كل شاشة (§٢٠).
///
/// أي محتوى قابل للتمرير لازم ياخد مسافة سفلية من هنا، وإلا آخر صف بيقعد
/// تحت الشريط العائم.
class TarteelNavGeometry {
  const TarteelNavGeometry._();

  /// ارتفاع الشريط + حافة الإيماءات + مسافة أمان.
  /// موضع حافة الشريط السفلية: `max(١٢dp, insets.bottom) + ١٢dp` (§١٩٫٧).
  ///
  /// رقم واحد مشتق بيتستخدم في الشريط وفي المشغّل اللي فوقه — بدل ما كل
  /// واحد يحسبه بنفسه، وبدل رقم مكتوب في تالت مكان.
  static double barBottom(BuildContext context) {
    final inset = MediaQuery.viewPaddingOf(context).bottom;
    return math.max(TarteelBottomNav.bottomGap, inset) +
        TarteelBottomNav.bottomGap;
  }

  static double contentBottomPadding(BuildContext context) =>
      barBottom(context) + TarteelBottomNav.barHeight;
}

/// شريط التنقل السفلي العائم (سبِك v5، القسم ١٧).
///
/// ١٥ ديسمبر ٢٠٢٦: أحمد قال عن الشريط القديم «حاسسها غريبة» (رسالة 138250773)،
/// والتصميم الجديد مش تلوين للقديم: شريط عائم عريض ٦٢، زوايا ٢٢، مسافة ١٦ من
/// الجنبين و١٢ من تحت، والتبويب المختار بس هو اللي بيبقى حبّة فيها أيقونته
/// واسمه، والباقي أيقونات ٢٢ مخفّفة. وفوق الشريط ستارة (scrim) ١٠٦ بارتفاع
/// بلون الخلفية عشان المحتوى يعدّي تحته ويتلاشى بدل ما يتقطع.
///
/// كل تبويب عقدة سيمانتكس واحدة باسمه وحالته، والضغط بيمشي في نفس المسار
/// اللي قارئ الشاشة بيستخدمه. مفيش ألوان مكتوبة هنا: كل لون من
/// `context.tarteelPalette`، فالشريط بيتبدّل مع الثيم المختار.
class TarteelBottomNav extends StatelessWidget {
  const TarteelBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  /// الأرقام كلها في [TarteelTokens] عشان الشاشات التانية تحسب مسافتها منها.
  static const double scrimHeight = TarteelTokens.navScrimHeight;
  static const double barHeight = TarteelTokens.navBarHeight;
  static const double sideMargin = TarteelTokens.navSideMargin;
  static const double bottomGap = TarteelTokens.navBottomGap;
  static const double radius = TarteelTokens.navRadius;

  /// أقل مسافة سفلية لأي محتوى قابل للتمرير عشان ما يعديش تحت الشريط.
  static const double contentInset = scrimHeight;

  /// مفاتيح للاختبار: الشريط والستارة.
  static const Key barKey = ValueKey<String>('tarteel-nav-bar');
  static const Key scrimKey = ValueKey<String>('tarteel-nav-scrim');

  final List<TarteelNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // الحافة السفلية للنظام (شريط الإيماءات): الشريط بيقعد فوقها والستارة
    // بتمتد تحتها.
    final systemInset = MediaQuery.viewPaddingOf(context).bottom;
    // §٢٠: الشريط على ٣٦dp فوق منطقة الإيماءات. القاعدة `max(12, inset) + 12`
    // مش `12 + inset`، عشان الجهاز اللي مالوش إيماءات (inset صفر) ما يلزقش
    // الشريط في الحرف.
    final barBottom = math.max(bottomGap, systemInset) + bottomGap;
    return SizedBox(
      height: scrimHeight + systemInset,
      child: Stack(
        children: <Widget>[
          // الستارة: المحتوى بيمر تحتها وبيتلاشى في لون الخلفية.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                key: scrimKey,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      palette.background.withValues(alpha: 0),
                      palette.background.withValues(alpha: 0.92),
                      palette.background,
                    ],
                    stops: const <double>[0, 0.45, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: sideMargin,
            right: sideMargin,
            bottom: barBottom,
            height: barHeight,
            child: Container(
              key: barKey,
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(
                  color: palette.text.withValues(alpha: isDark ? 0.06 : 0.08),
                ),
                // ظل الشريط من نفس معادلة الثيم (١٦ ديسمبر ٢٠٢٦).
                boxShadow: <BoxShadow>[context.tarteelShadow],
              ),
              child: Row(
                children: <Widget>[
                  for (final (index, item) in items.indexed)
                    Expanded(
                      child: _NavTab(
                        item: item,
                        selected: index == selectedIndex,
                        onTap: () => onSelected(index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTab extends StatelessWidget {
  const _NavTab({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final TarteelNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    // ١٧ ديسمبر ٢٠٢٦ — قرار أحمد: **كل تبويب بيعرض اسمه دايمًا**، والتمييز
    // بين المختار والباقي باللون والخلفية مش بإنه الوحيد اللي عنده كلمة.
    //
    // اللي قبله: اللافتة كانت بتظهر للمختار بس، والباقي أيقونات عريانة —
    // وده الشكل اللي أحمد وصفه «حاسسها غريبة». ومع خمسة تبويبات بقى أوضح.
    //
    // التخطيط بقى عمودي (أيقونة فوق واسم تحت) لأن الأفقي مش بيدخل:
    // أيقونة ٢٢ + فاصل ٥ + أوسع لافتة ٤٢٫٨ = ٦٩٫٨dp في خانة ٧١٫٦dp،
    // يعني صفر حشوة. العمودي بيسيب ٤٢٫٨dp كأوسع عرض والميزانية ٧١٫٦.
    return Semantics(
      key: item.key,
      container: true,
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Center(
            child: AnimatedContainer(
              duration: TarteelTokens.motion,
              curve: TarteelTokens.motionCurve,
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                // حبّة شفافة بلون التمييز للمختار بس — التمييز لون مش كلمة.
                color: selected
                    ? palette.accent.withValues(
                        alpha: TarteelTokens.navPillWashOpacity,
                      )
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    item.icon,
                    size: 20,
                    // §٢٠: غير المختار أيقونة بلون text.muted، والمختار بلون التمييز.
                    color: selected ? palette.accent : palette.mutedText,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.label,
                    maxLines: 1,
                    // مفيش ellipsis: البوابة إن الاسم بيدخل كامل (تست بيقيسه)،
                    // مش إنه بيتقصّر بهدوء.
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 10.5,
                      height: 1.45,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? palette.accent : palette.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// تبويبات الشريط الخمسة — **مصدر واحد** للتطبيق واللقطات.
///
/// السبب (١٦ ديسمبر ٢٠٢٦): هارنس اللقطات كان بيكرّر قايمة الأيقونات بنفسه،
/// فبعد ما الأيقونات اتوحّدت في `main.dart` اللقطة فضلت بتصوّر القايمة القديمة
/// (ساعة بإطار رفيع) وأنا بعت الصورة على إنها من الكود الجديد. قايمة مكرّرة
/// في الهارنس = هارنس بيصوّر نفسه مش التطبيق.
List<TarteelNavItem> tarteelNavItems(AppLocalizations l10n) => <TarteelNavItem>[
      // عيلة واحدة: كلها مصمتة. مفيش نسخة outlined للبوصلة
      // (`Icons.explore_outlined` حلقة رفيعة ٦٤٦ بكسل حبر مقابل ٩٧٢ للمصمتة)،
      // فالعيلة المصمتة هي الوحيدة اللي الأربعة فيها داخل ±٢٥٪ من الوسيط:
      // ٧٤٦ · ٩٧٢ · ١٠٦١ · ١٠٦٩.
      TarteelNavItem(
          tab: TarteelTab.favorites,
          icon: Icons.favorite_border,
          // «مفضلة» بلا «ال»: قِيس إن «المفضلة» ٨٠٫٥dp والنصيب ٧١٫٦dp.
          label: l10n.tabFavoritesNav),
      TarteelNavItem(
          tab: TarteelTab.mushaf, icon: Icons.menu_book, label: l10n.tabMushaf),
      TarteelNavItem(
          tab: TarteelTab.prayerTimes,
          icon: Icons.access_time_filled,
          label: l10n.tabPrayerTimes),
      TarteelNavItem(
          tab: TarteelTab.qibla, icon: Icons.explore, label: l10n.tabQibla),
      // §٢٠: تبويب الإعدادات ترس، مش شرائح ضبط.
      TarteelNavItem(
          tab: TarteelTab.settings,
          icon: Icons.settings,
          label: l10n.tabSettings),
    ];

import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/about_page.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/components/reciter_picker.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/asma_allah_page.dart';
import 'package:quran_fi/pages/hadith_page.dart';
import 'package:quran_fi/pages/radio_page.dart';
import 'package:quran_fi/pages/videos_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/reminders_page.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/tasbih_page.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:share_plus/share_plus.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late Recitator defaultRecitator;
  final pageManager = getIt<PageManager>();
  final reminder = getIt<ReminderSettings>();
  int reminderPlanCount = 0;
  late final List<Recitator> recitations;
  int defaultRecitatorId = 7;

  /// إعدادات القراءة: تشغيل آية-آية وشكل التعليم.
  final ReadingSettings _readingSettings = const ReadingSettings();
  bool versePlaybackEnabled = true;
  VerseHighlightStyle verseHighlightStyle = VerseHighlightStyle.fill;

  @override
  void initState() {
    super.initState();
    recitations = pageManager.recitators;
    _loadPrefs();
    reminder.load();
    _loadReminderCount();
    _loadReadingSettings();
  }

  Future<void> _loadReadingSettings() async {
    final enabled = await _readingSettings.versePlaybackEnabled();
    final style = await _readingSettings.highlightStyle();
    if (!mounted) return;
    setState(() {
      versePlaybackEnabled = enabled;
      verseHighlightStyle = style;
    });
  }

  Future<void> _setVersePlayback(bool value) async {
    await _readingSettings.setVersePlaybackEnabled(value);
    if (!mounted) return;
    setState(() => versePlaybackEnabled = value);
  }

  Future<void> _setHighlightStyle(VerseHighlightStyle style) async {
    await _readingSettings.setHighlightStyle(style);
    if (!mounted) return;
    setState(() => verseHighlightStyle = style);
  }

  /// (٤) مجدول تذكير الورد. مش مسجّل في بعض الاختبارات، فبنسأل الأول.
  ReminderScheduler? get _wirdScheduler =>
      getIt.isRegistered<ReminderScheduler>()
          ? getIt<ReminderScheduler>()
          : null;

  /// تشغيل/إيقاف تذكير الورد اليومي. التشغيل بيطلب إذن الإشعارات.
  Future<void> _toggleWirdReminder(bool value) async {
    final scheduler = _wirdScheduler;
    if (scheduler == null) return;
    if (value) {
      final granted = await scheduler.enable();
      if (!mounted) return;
      setState(() {});
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('الإشعارات مقفولة من إعدادات النظام، فالتذكير مش هيوصل.'),
        ));
      }
      return;
    }
    await scheduler.disable();
    if (mounted) setState(() {});
  }

  /// اختيار وقت التذكير. أي تغيير بيعيد الجدولة فورًا.
  Future<void> _pickWirdTime() async {
    final scheduler = _wirdScheduler;
    if (scheduler == null) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: reminder.hour, minute: reminder.minute),
    );
    if (picked == null || !mounted) return;
    await reminder.setTime(hour: picked.hour, minute: picked.minute);
    await scheduler.sync();
    if (mounted) setState(() {});
  }

  /// خطة التذكيرات إن كانت مسجّلة (بعض الاختبارات تبني الشاشة بلا تسجيل).
  ReminderPlan? get _reminderPlan =>
      getIt.isRegistered<ReminderPlan>() ? getIt<ReminderPlan>() : null;

  /// عدد التذكيرات المفعّلة، بيظهر في صف «التذكير».
  Future<void> _loadReminderCount() async {
    final reminderPlan = _reminderPlan;
    if (reminderPlan == null) return;
    await reminderPlan.load();
    if (!mounted) return;
    setState(() => reminderPlanCount = reminderPlan.enabledItems.length);
  }

  void _shareHandler(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final ShareResult result =
        await SharePlus.instance.share(ShareParams(text: l10n.shareMessage));
    if (result.status == ShareResultStatus.success && context.mounted) {
      showSnackBar(context, l10n.thanksForSharing);
    }
  }

  Future<void> _loadPrefs() async {
    defaultRecitatorId =
        await (SharedPrefs.getDefaultRecitator()) ?? defaultRecitatorId;
    setState(() {
      defaultRecitator =
          recitations.firstWhere((reciter) => reciter.id == defaultRecitatorId);
    });
  }

  void changeReciter(Recitator? newRecitator) async {
    if (newRecitator != null) {
      setState(() {
        defaultRecitator = newRecitator;
        defaultRecitatorId = newRecitator.id;
      });
      SharedPrefs.setDefaultRecitator(newRecitator.id);
      await pageManager.setDefaultRecitator(newRecitator.id);
    }
  }

  void openRecitatorsSetting() {
    showDialog(
      context: context,
      builder: (dialogContext) => ReciterPickerDialog(
        reciters: recitations,
        selectedId: defaultRecitator.id,
        onPick: (reciter) {
          changeReciter(reciter);
          Navigator.of(dialogContext).pop();
        },
      ),
    );
  }

  /// اسم شكل قائمة السور كما يظهر في الإعدادات.
  String listShapeName(AppLocalizations l10n, SurahListShape shape) =>
      switch (shape) {
        SurahListShape.current => l10n.shapeListCurrent,
        SurahListShape.cards => l10n.shapeCards,
        SurahListShape.flat => l10n.shapeFlat,
        SurahListShape.grid => l10n.shapeGrid,
      };

  /// اسم شكل المشغّل كما يظهر في الإعدادات.
  String playerShapeName(AppLocalizations l10n, PlayerShape shape) =>
      switch (shape) {
        PlayerShape.current => l10n.shapePlayerCurrent,
        PlayerShape.fullCover => l10n.shapeFullCover,
        PlayerShape.floating => l10n.shapeFloating,
        PlayerShape.minimal => l10n.shapeMinimal,
      };

  /// نافذة اختيار شكل: التبديل فوري ويُحفظ محليًا (قرار أحمد 9 ديسمبر 2026).
  void _openShapePicker<T>({
    required String title,
    required List<T> values,
    required T selected,
    required String Function(T) label,
    required Future<void> Function(T) onPick,
  }) {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(TarteelTokens.spaceMd),
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: TarteelTokens.headingFontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(dialogContext).colorScheme.onSurface,
                ),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final value in values)
                    ListTile(
                      title: Text(
                        label(value),
                        style: const TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily),
                      ),
                      trailing: value == selected
                          ? Icon(Icons.check,
                              color:
                                  Theme.of(dialogContext).colorScheme.primary)
                          : null,
                      onTap: () async {
                        await onPick(value);
                        if (dialogContext.mounted) {
                          Navigator.of(dialogContext).pop();
                        }
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// إعدادات الأذان: الصوت الحالي (لو الخدمة مسجّلة في هذا التشغيل).
  PrayerSettings? get _prayerSettings =>
      getIt.isRegistered<PrayerSettings>() ? getIt<PrayerSettings>() : null;

  /// اسم المؤذن لصوت الأذان المختار. الأصوات اللي مش عندها اسم مؤذن مكتوب
  /// في الإسناد بتقول «بلا اسم مؤذن» بدل ما تخترع اسمًا.
  String get _muezzinLabel {
    // الخدمة مش مسجّلة (بعض الاختبارات) → الافتراضي أذان مكة، وهو بلا اسم
    // مؤذن في الإسناد، فبيظهر «غير محدد».
    final sound = _prayerSettings?.sound ?? PrayerSound.fallback;
    if (sound == PrayerSound.fajr) return 'بسيم عزامي';
    if (!sound.adhan) return 'نغمة تنبيه';
    return 'غير محدد';
  }

  /// يفتح اختيار صوت الأذان. الاختيار بيتحفظ في إعدادات المواقيت، والجدولة
  /// بتتزامن معاه زي ما بيحصل في شاشة المواقيت.
  void _pickAdhanSound() {
    final settings = _prayerSettings;
    if (settings == null) return;
    _openShapePicker<PrayerSound>(
      title: 'صوت الأذان',
      values: PrayerSound.values,
      selected: settings.sound,
      label: (sound) => sound.arabic,
      onPick: (sound) async {
        await settings.setSound(sound);
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final viewShapes = context.watch<ViewShapeProvider>();

    // صفحة واحدة قابلة للتمرير، بأقسام بالترتيب اللي في التصميم (سبِك v5،
    // القسم ١٧): الثيم، الأذان، القراءة، التنبيهات، الموقع. الصفوف اللي
    // كانت موجودة قبل التصميم (الختمة، الأذكار، الأحاديث…) باقية تحت
    // «المحتوى» و«عن التطبيق» عشان ما تتقفلش على المستخدم.
    //
    // المسافة السفلية = ارتفاع الشريط العائم، وإلا آخر صف بيتغطى بيه.
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: TarteelTokens.navScrimHeight),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ---------- الترويسة ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TarteelTokens.spaceLg,
              TarteelTokens.spaceMd,
              TarteelTokens.spaceLg,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الإعدادات',
                  style: TextStyle(
                    fontFamily: TarteelTokens.headingFontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: context.tarteelPalette.text,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'الثيم والأذان والقراءة والتنبيهات',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 13,
                    color: context.tarteelPalette.secondaryText,
                  ),
                ),
              ],
            ),
          ),

          // ---------- الثيم ----------
          _SectionTitle('الثيم'),
          _ThemeCards(
            selectedId: context.watch<ThemeProvider>().spec.id,
            onPick: (id) => context.read<ThemeProvider>().selectTheme(id),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TarteelTokens.spaceLg,
              TarteelTokens.spaceXs,
              TarteelTokens.spaceLg,
              0,
            ),
            child: Text(
              'الثيم المختار يُطبَّق على كل الشاشات والودجت فورًا.',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                height: 1.5,
                color: context.tarteelPalette.secondaryText,
              ),
            ),
          ),

          // ---------- الأذان ----------
          _SectionTitle('الأذان'),
          Semantics(
            button: true,
            label: 'صوت الأذان',
            child: InkWell(
              onTap: _pickAdhanSound,
              child: settingsTile(context,
                  title: 'صوت الأذان',
                  child: Text(_prayerSettings?.sound.arabic ?? 'أذان مكة')),
            ),
          ),
          Semantics(
            button: true,
            label: 'المؤذن',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutPage()),
              ),
              child: settingsTile(context,
                  title: 'المؤذن', child: Text(_muezzinLabel)),
            ),
          ),
          Semantics(
            button: true,
            label: 'مواقيت الصلاة والأذان',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrayerTimesPage()),
              ),
              child: settingsTile(context,
                  title: 'مواقيت الصلاة',
                  child: const Icon(Icons.mosque_outlined)),
            ),
          ),

          // ---------- القراءة ----------
          _SectionTitle('القراءة'),
          Semantics(
            container: true,
            excludeSemantics: true,
            toggled: versePlaybackEnabled,
            label: 'تشغيل آية-آية',
            onTap: () => _setVersePlayback(!versePlaybackEnabled),
            child: settingsTile(context,
                title: 'تشغيل آية-آية',
                child: MergeSemantics(
                  child: SizedBox(
                    height: 32,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: Semantics(
                        label: 'تشغيل آية-آية',
                        toggled: versePlaybackEnabled,
                        child: CupertinoSwitch(
                          value: versePlaybackEnabled,
                          activeTrackColor:
                              Theme.of(context).colorScheme.primary,
                          onChanged: _setVersePlayback,
                        ),
                      ),
                    ),
                  ),
                )),
          ),
          Semantics(
            button: true,
            label: 'شكل تعليم الآية',
            child: InkWell(
              onTap: () => _openShapePicker<VerseHighlightStyle>(
                title: 'شكل تعليم الآية',
                values: VerseHighlightStyle.values,
                selected: verseHighlightStyle,
                label: (style) => style == VerseHighlightStyle.fill
                    ? 'خلفية بلون التطبيق'
                    : 'خط تحت الآية',
                onPick: _setHighlightStyle,
              ),
              child: settingsTile(context,
                  title: 'شكل تعليم الآية',
                  child: Text(verseHighlightStyle == VerseHighlightStyle.fill
                      ? 'خلفية'
                      : 'خط تحت')),
            ),
          ),
          Semantics(
            button: true,
            label: l10n.defaultReciter,
            child: InkWell(
                onTap: openRecitatorsSetting,
                child: settingsTile(context,
                    title: l10n.defaultReciter,
                    child: Text(reciterNameAr(recitations
                        .firstWhere((reciter) =>
                            reciter.id == (defaultRecitatorId)) // Mishari
                        .name)))),
          ),
          Semantics(
            button: true,
            label: l10n.listShapeLabel,
            child: InkWell(
                onTap: () => _openShapePicker<SurahListShape>(
                      title: l10n.listShapeLabel,
                      values: SurahListShape.values,
                      selected: viewShapes.listShape,
                      label: (shape) => listShapeName(l10n, shape),
                      onPick: viewShapes.setListShape,
                    ),
                child: settingsTile(context,
                    title: l10n.listShapeLabel,
                    child: Text(listShapeName(l10n, viewShapes.listShape)))),
          ),
          Semantics(
            button: true,
            label: l10n.playerShapeLabel,
            child: InkWell(
                onTap: () => _openShapePicker<PlayerShape>(
                      title: l10n.playerShapeLabel,
                      values: PlayerShape.values,
                      selected: viewShapes.playerShape,
                      label: (shape) => playerShapeName(l10n, shape),
                      onPick: viewShapes.setPlayerShape,
                    ),
                child: settingsTile(context,
                    title: l10n.playerShapeLabel,
                    child:
                        Text(playerShapeName(l10n, viewShapes.playerShape)))),
          ),
          Semantics(
            container: true,
            excludeSemantics: true,
            button: true,
            label: 'المتابعة للسورة اللي بعدها',
            toggled: pageManager.autoNextNotifier.value,
            onTap: () => setState(() =>
                pageManager.setAutoNext(!pageManager.autoNextNotifier.value)),
            child: settingsTile(
              context,
              title: 'المتابعة للسورة اللي بعدها',
              child: MergeSemantics(
                child: SizedBox(
                  height: 32,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: CupertinoSwitch(
                      value: pageManager.autoNextNotifier.value,
                      activeTrackColor: Theme.of(context).colorScheme.primary,
                      onChanged: (value) =>
                          setState(() => pageManager.setAutoNext(value)),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ---------- التنبيهات ----------
          _SectionTitle('التنبيهات'),
          // تذكير الورد اليومي (٤): كان الكود موجود ومحدش بينده عليه.
          // «تذكير» مش «تدكير» — التصميم فيه خطأ مطبعي ومش بناخده.
          Semantics(
            container: true,
            excludeSemantics: true,
            toggled: reminder.enabled,
            label: 'تذكير الورد اليومي',
            child: SwitchListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceLg),
              secondary: Icon(Icons.menu_book_outlined,
                  color: Theme.of(context).colorScheme.inversePrimary),
              title: const Text('تذكير الورد اليومي'),
              subtitle: Text(
                reminder.enabled
                    ? 'كل يوم الساعة ${reminder.label}'
                    : 'متوقف · اختار وقت يناسبك',
              ),
              value: reminder.enabled,
              onChanged: _toggleWirdReminder,
            ),
          ),
          if (reminder.enabled)
            Semantics(
              button: true,
              label: 'وقت تذكير الورد',
              child: InkWell(
                onTap: _pickWirdTime,
                child: settingsTile(
                  context,
                  title: 'وقت التذكير',
                  child: const Icon(Icons.schedule_outlined),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: 'التذكيرات',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RemindersPage()),
              ),
              child: settingsTile(context,
                  title: 'تذكيرات المواعيد',
                  child: const Icon(Icons.alarm_outlined)),
            ),
          ),
          Semantics(
            button: true,
            label: l10n.downloads,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DownloadsPage()),
              ),
              child: settingsTile(context,
                  title: l10n.downloads,
                  child: const Icon(Icons.download_outlined)),
            ),
          ),

          // ---------- الموقع ----------
          _SectionTitle('الموقع'),
          Semantics(
            button: true,
            label: 'الموقع',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrayerTimesPage()),
              ),
              child: settingsTile(context,
                  title: 'الموقع',
                  child: Text(
                    _prayerSettings?.city.nameAr ?? 'من المواقيت',
                  )),
            ),
          ),

          // ---------- المحتوى ----------
          _SectionTitle('المحتوى'),
          Semantics(
            button: true,
            label: 'الختمة',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const KhatmaPage()),
              ),
              child: settingsTile(context,
                  title: 'الختمة', child: const Icon(Icons.flag_outlined)),
            ),
          ),
          Semantics(
            button: true,
            label: 'الأذكار',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AzkarPage()),
              ),
              child: settingsTile(context,
                  title: 'الأذكار', child: const Icon(Icons.auto_stories)),
            ),
          ),
          Semantics(
            button: true,
            label: l10n.tasbih,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TasbihPage()),
              ),
              child: settingsTile(context,
                  title: l10n.tasbih, child: const Icon(Icons.circle_outlined)),
            ),
          ),
          Semantics(
            button: true,
            label: 'أسماء الله الحسنى',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AsmaAllahPage()),
              ),
              child: settingsTile(context,
                  title: 'أسماء الله الحسنى',
                  child: const Icon(Icons.auto_awesome_outlined)),
            ),
          ),
          Semantics(
            button: true,
            label: 'الأحاديث',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const HadithPage()),
              ),
              child: settingsTile(context,
                  title: 'الأحاديث',
                  child: const Icon(Icons.menu_book_outlined)),
            ),
          ),
          Semantics(
            button: true,
            label: 'إذاعات القرآن',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RadioPage()),
              ),
              child: settingsTile(context,
                  title: 'إذاعات القرآن', child: const Icon(Icons.radio)),
            ),
          ),
          Semantics(
            button: true,
            label: 'تلاوات مرئية',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const VideosPage()),
              ),
              child: settingsTile(context,
                  title: 'تلاوات مرئية',
                  child: const Icon(Icons.ondemand_video_outlined)),
            ),
          ),
          Semantics(
            button: true,
            label: 'الودجت',
            child: InkWell(
              onTap: () => showWidgetDialog(context),
              child: settingsTile(context,
                  title: 'الودجت', child: const Icon(Icons.widgets_outlined)),
            ),
          ),

          // ---------- عن التطبيق ----------
          _SectionTitle('عن التطبيق'),
          Semantics(
            button: true,
            label: l10n.shareApp,
            child: InkWell(
                onTap: () => _shareHandler(context),
                child: settingsTile(context,
                    title: l10n.shareApp, child: const Icon(Icons.share))),
          ),
          Semantics(
            button: true,
            label: l10n.aboutApp,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutPage()),
              ),
              child: settingsTile(context,
                  title: l10n.aboutApp, child: const Icon(Icons.info_outline)),
            ),
          ),
        ],
      ),
    );
  }
}

/// عنوان قسم في الإعدادات (الثيم، الأذان، القراءة…).
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceLg,
        TarteelTokens.spaceLg,
        TarteelTokens.spaceLg,
        TarteelTokens.spaceXs,
      ),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: TarteelTokens.headingFontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: context.tarteelPalette.secondaryText,
        ),
      ),
    );
  }
}

/// بطاقات الثيمات الأربعة في حاوية واحدة، والترتيب من اليمين زي التصميم.
class _ThemeCards extends StatelessWidget {
  const _ThemeCards({required this.selectedId, required this.onPick});

  final String selectedId;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: TarteelTokens.spaceLg),
      padding: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceSm,
        vertical: TarteelTokens.spaceSm,
      ),
      decoration: BoxDecoration(
        color: context.tarteelPalette.surface,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Row(
        children: <Widget>[
          for (final theme in kTarteelThemeSet)
            Expanded(
              child: _ThemePreviewCard(
                theme: theme,
                selected: theme.id == selectedId,
                onTap: () => onPick(theme.id),
              ),
            ),
        ],
      ),
    );
  }
}

/// بطاقة ثيم واحدة: ٧٤×٥٦ بتعرض الثيم نفسه (خلفيته، قوس المحراب الذهبي،
/// شريط التاريخ الهجري، وشريط الوقت بلون التمييز)، والاسم تحتها.
class _ThemePreviewCard extends StatelessWidget {
  const _ThemePreviewCard({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final TarteelThemeSpec theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = theme.palette;
    final labelColor = selected
        ? context.tarteelPalette.text
        : context.tarteelPalette.secondaryText;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: theme.nameAr,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 74,
                height: 56,
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected
                        ? context.tarteelPalette.accent
                        : palette.secondaryText.withValues(alpha: 0.35),
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: selected
                      ? <BoxShadow>[
                          BoxShadow(
                            color: context.tarteelPalette.accent
                                .withValues(alpha: 0.35),
                            blurRadius: 12,
                          ),
                        ]
                      : null,
                ),
                child: Stack(
                  children: <Widget>[
                    // شريط التاريخ الهجري (ذهبي) فوق.
                    Positioned(
                      top: 7,
                      right: 7,
                      left: 7,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          width: 30,
                          height: 3,
                          decoration: BoxDecoration(
                            color: palette.gold,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                    // قوس المحراب.
                    Align(
                      alignment: const Alignment(0, -0.25),
                      child: Container(
                        width: 18,
                        height: 22,
                        decoration: BoxDecoration(
                          color: palette.gold.withValues(alpha: 0.18),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(9),
                            bottom: Radius.circular(3),
                          ),
                          border: Border.all(color: palette.gold, width: 1.2),
                        ),
                      ),
                    ),
                    // شريط الوقت: سطح الثيم وفوقه شريط بلون التمييز.
                    Positioned(
                      left: 7,
                      right: 7,
                      bottom: 7,
                      child: Container(
                        height: 9,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        alignment: Alignment.centerRight,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Container(
                          width: 20,
                          height: 3,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                    if (selected)
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Icon(
                          Icons.check_circle,
                          size: 13,
                          color: context.tarteelPalette.accent,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                theme.nameAr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: labelColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget settingsTile(BuildContext context,
        {required String title, Widget? child}) =>
    Container(
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(TarteelTokens.radiusMd)),
      // الصف ٥٠ ارتفاع في التصميم، ومينفعش يقل عن ٤٨ (أقل مسافة لمس).
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceMd, vertical: 12),
      margin: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceLg, vertical: 4),
      // R5 (١٢ ديسمبر ٢٠٢٦): العنوان كان بيتقرا مرتين («مواقيت الصلاة، مواقيت
      // الصلاة») لأن Semantics(label:) برة وText(title) جوّه. النص المرئي
      // زي ما هو، لكنه خارج شجرة الإتاحة؛ الاسم يجي من Semantics المسمّاة
      // مرة واحدة، والقيمة (الابن) بتتدمج معاها بـMergeSemantics.
      child: MergeSemantics(
          child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // dark mode
          Expanded(
            child: ExcludeSemantics(
              child: Text(
                title,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
          const SizedBox(width: TarteelTokens.spaceSm),

          if (child != null) child
        ],
      )),
    );

/// إرشاد إضافة ودجت آية اليوم وزر تحديث فوري (FR-34).
Future<void> showWidgetDialog(BuildContext context) async {
  final bridge = HomeWidgetBridge();
  // الرسالة تتبع المنصة اللي التطبيق شغال عليها فعلًا، مش نتيجة نداء الجسر:
  // لو النداء فشل لأي سبب على أندرويد كانت الرسالة بتقول «أندرويد فقط» وهو
  // بالفعل على أندرويد. النداء يُستعمل للتحديث فقط.
  final supported = defaultTargetPlatform == TargetPlatform.android;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('ودجت ترتيل'),
      content: Text(
        supported
            ? 'أضف ودجت ترتيل من شاشة الهوم: اضغط مطوّلًا على الشاشة، '
                'ثم الودجت، ثم ترتيل. الودجت يعرض آية اليوم.'
            : 'الودجت متاح على أندرويد فقط.',
      ),
      actions: [
        if (supported)
          TextButton(
            onPressed: () async {
              // مفيش تحميل مصحف: الـnative بيحسب آية اليوم من جدوله المضمّن
              // (نفس نص صفحة القراءة)، فالزر بيرد فورًا.
              final ok = await bridge.refresh();
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(ok
                      ? 'تم تحديث الودجت بآية اليوم'
                      // R2: مفيش استثناء خام بالعين للمستخدم — الرسالة عربية
                      // والتقني في السجل بس.
                      : 'تعذّر تحديث الودجت. اتأكد إن الودجت مضاف للشاشة الرئيسية وجرّب تاني.'),
                ),
              );
            },
            child: const Text('حدّث الآن'),
          ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('تم'),
        ),
      ],
    ),
  );
}

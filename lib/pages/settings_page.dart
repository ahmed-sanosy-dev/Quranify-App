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
import 'package:quran_fi/pages/qibla_page.dart';
import 'package:quran_fi/pages/reminders_page.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/pages/tasbih_page.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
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
        SurahListShape.current => l10n.shapeCurrent,
        SurahListShape.cards => l10n.shapeCards,
        SurahListShape.flat => l10n.shapeFlat,
        SurahListShape.grid => l10n.shapeGrid,
      };

  /// اسم شكل المشغّل كما يظهر في الإعدادات.
  String playerShapeName(AppLocalizations l10n, PlayerShape shape) =>
      switch (shape) {
        PlayerShape.current => l10n.shapeCurrent,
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final viewShapes = context.watch<ViewShapeProvider>();

    // الشاشة قابلة للتمرير: صفوف الإعدادات زادت فصارت تتجاوز ارتفاع الشاشة.
    return SingleChildScrollView(
      child: Column(
        children: [
          // dark and light mode
          // عقدة واحدة للتسمية والحالة والفعل: قبل كده كان فيه عقدة للصف
          // وعقدة للسويتش بنفس الاسم، فقارئ الشاشة يقولها مرتين.
          Semantics(
              container: true,
              excludeSemantics: true,
              button: true,
              label: l10n.darkMode,
              toggled: themeProvider.isDarkMode,
              onTap: () => themeProvider.toggleTheme(),
              child: settingsTile(context,
                  title: l10n.darkMode,
                  child:

                      // switch: تسمية لقارئ الشاشة ومساحة لمس 48×48 (FR-24)
                      MergeSemantics(
                    child: SizedBox(
                      height: 48,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        // التسمية على السويتش نفسه: لما كانت على غلاف فوقه،
                        // عقدة السويتش كانت بتفضل بدون اسم في شجرة الإتاحة.
                        child: Semantics(
                          label: l10n.darkMode,
                          toggled: themeProvider.isDarkMode,
                          child: CupertinoSwitch(
                            value: themeProvider.isDarkMode,
                            activeTrackColor:
                                Theme.of(context).colorScheme.primary,
                            onChanged: (_) => themeProvider.toggleTheme(),
                          ),
                        ),
                      ),
                    ),
                  ))),

          // تشغيل الآية-آية في صفحة القراءة.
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
                    height: 48,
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

          // شكل تعليم الآية اللي بتتقرا.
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

          // R5-١: كان هنا صف «تذكير الورد» بيفتح نفس شاشة «تذكيرات المواعيد»
          // اللي تحت، فبقى فيه مدخلين لنفس الشاشة. المدخل الوحيد بقى
          // «تذكيرات المواعيد»، وتذكير الورد جوّاه زي ما هو.

          // defualt recitator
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

          // شكل قائمة السور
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

          // شكل المشغّل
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

          // متابعة السورة اللي بعدها (أحمد، ١٠ ديسمبر ٢٠٢٦): كانت مش موجودة
          // أصلًا، فآخر السورة كان بيقف. المفتاح ظاهر هنا والافتراضي مفعّل.
          // عقدة واحدة للتسمية والحالة والفعل (زي سويتش الوضع الليلي).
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
                  height: 48,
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

          // Share App Button
          Semantics(
            button: true,
            label: l10n.shareApp,
            child: InkWell(
                onTap: () => _shareHandler(context),
                child: settingsTile(context,
                    title: l10n.shareApp, child: const Icon(Icons.share))),
          ),

          // الختمة (FR-30)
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

          // الأذكار (FR-28)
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

          // الودجت (FR-34)
          Semantics(
            button: true,
            label: 'الودجت',
            child: InkWell(
              onTap: () => showWidgetDialog(context),
              child: settingsTile(context,
                  title: 'الودجت', child: const Icon(Icons.widgets_outlined)),
            ),
          ),

          // السبحة الرقمية (FR-29)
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

          // مواقيت الصلاة والأذان (م٢)
          Semantics(
            button: true,
            label: 'مواقيت الصلاة',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrayerTimesPage()),
              ),
              child: settingsTile(context,
                  title: 'مواقيت الصلاة',
                  child: const Icon(Icons.mosque_outlined)),
            ),
          ),

          // القبلة (طلب أحمد، ١٠ ديسمبر ٢٠٢٦): بوصلة من حسّاس الجهاز بلا إنترنت.
          Semantics(
            button: true,
            label: 'القبلة',
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const QiblaPage()),
              ),
              child: settingsTile(context,
                  title: 'القبلة', child: const Icon(Icons.explore_outlined)),
            ),
          ),

          // أسماء الله الحسنى (طلب أحمد، ١٠ ديسمبر ٢٠٢٦)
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

          // الأحاديث (طلب أحمد، ١١ ديسمبر ٢٠٢٦): ١٩١١ حديثًا مخزّنة مع التطبيق،
          // بتفتح وتُبحث وتُقرأ بلا إنترنت.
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

          // إذاعات القرآن (طلب أحمد، ١١ ديسمبر ٢٠٢٦): بثّ مباشر بنفس المشغّل.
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

          // التلاوات المرئية (طلب أحمد، ١١ ديسمبر ٢٠٢٦): فيديو داخل التطبيق.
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

          // تذكيرات المواعيد (ت٦)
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

          // تذكير الورد اليومي (٤): كان الكود موجود ومحدش بينده عليه.
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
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

          // التنزيلات (FR-25 وFR-33)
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

          // About: licence notice and credits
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

Widget settingsTile(BuildContext context,
        {required String title, Widget? child}) =>
    Container(
      decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(TarteelTokens.radiusMd)),
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      margin: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceLg, vertical: TarteelTokens.spaceXs),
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

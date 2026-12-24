import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/pages/screens_b/about_screen.dart';
import 'package:quran_fi/pages/screens_b/asma_allah_screen.dart';
import 'package:quran_fi/pages/screens_b/hadith_screen.dart';
import 'package:quran_fi/pages/screens_b/radio_screen.dart';
import 'package:quran_fi/pages/screens_b/tasbih_screen.dart';
import 'package:quran_fi/pages/screens_b/videos_screen.dart';

import 'package:provider/provider.dart';
import 'package:quran_fi/components/drill_chevron.dart';
import 'package:quran_fi/components/notification_permission_banner.dart';
import 'package:quran_fi/components/playback_speed_sheet.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/consts/adhan_credits.dart';
import 'package:quran_fi/consts/view_shapes.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/models/recitator.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/azkar_page.dart';
import 'package:quran_fi/components/reciter_picker.dart';
import 'package:quran_fi/pages/khatma_page.dart';
import 'package:quran_fi/pages/tilawa_video_page.dart';
import 'package:quran_fi/pages/prayer_times_page.dart';
import 'package:quran_fi/pages/reminders_page.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/pages/downloads_page.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:quran_fi/services/adhan_toggle.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/bundled_translation.dart';
import 'package:quran_fi/services/translation_source.dart';
import 'package:quran_fi/services/reading_settings.dart';
import 'package:quran_fi/services/word_timings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/consts/tasbih_adhkar.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/app_themes.dart';
import 'package:quran_fi/pages/widgets/tarteel_bottom_nav.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:share_plus/share_plus.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.translationsLoader});

  /// مصدر الترجمات المشحونة. الافتراضي بيقرا الأصول، والتست بيحقن قايمة
  /// ثابتة — الصفحة كانت بتقرا `rootBundle` جوه `initState`، فقيمة صف
  /// «الترجمة» كانت بتوصل متأخر أو ماتوصلش حسب توقيت التشغيل، والإطار
  /// الذهبي كان بيصوّر «بتتحمّل…» بدل الشاشة.
  final Future<List<TranslationMeta>> Function()? translationsLoader;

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
  bool wordByWordEnabled = false;

  /// القارئ المختار عنده توقيتات كلمات؟ null = لسه بنسأل الخادم.
  bool? _reciterHasWordTimings;

  /// بيانات الترجمة المضمّنة (الناشر والنسخة) — من الأصل مش من نص مكتوب.
  TranslationMeta? _translationMeta;

  /// كل الترجمات اللي في الأصول، والمختارة منها.
  List<TranslationMeta> _translations = const [];
  String? _translationKey;
  VerseHighlightStyle verseHighlightStyle = VerseHighlightStyle.color;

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
    final wordByWord = await _readingSettings.wordByWordEnabled();
    if (!mounted) return;
    setState(() {
      versePlaybackEnabled = enabled;
      verseHighlightStyle = style;
      wordByWordEnabled = wordByWord;
    });
    _checkWordVoice();
    // ٢١ ديسمبر ٢٠٢٦: العربي الأول (المختصر في التفسير) والافتراضي عربي،
    // وبعده الترجمات المحزومة.
    final translations =
        await (widget.translationsLoader ?? translationChoices)();
    final stored = await _readingSettings.translationKey();
    if (!mounted) return;
    final chosen = translations.where((m) => m.key == stored).firstOrNull ??
        translations.firstOrNull;
    setState(() {
      _translations = translations;
      _translationKey = chosen?.key;
      _translationMeta = chosen;
    });
  }

  /// اختيار الترجمة: القائمة من الأصول، فمستحيل تعرض ترجمة مش مضمّنة.
  Future<void> _pickTranslation() async {
    if (_translations.isEmpty) {
      await _loadReadingSettings();
    }
    if (!mounted) return;
    final picked = await showDialog<TranslationMeta>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('الترجمة تحت الآية'),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              // صفوف اختيار من لغة الأسطح: ٥٢dp وخط فاصل، والاختيار علامة
              // على الشمال (نفس شكل أي صف اختيار في التطبيق).
              for (final meta in _translations)
                SurfaceRow(
                  title: translationRowLabel(meta),
                  subtitle: 'النسخة ${meta.version}',
                  trailing: meta.key == _translationKey
                      ? Icon(Icons.check,
                          color: Theme.of(context).colorScheme.primary)
                      : null,
                  onTap: () => Navigator.of(dialogContext).pop(meta),
                ),
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text(
                  'النص يُعرض كما أصدره الناشر بلا تعديل. العربي (المختصر في '
                  'التفسير) بيتنزّل عند أول استخدام ويتخزّن على الجهاز.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('تمام'),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await _readingSettings.setTranslationKey(picked.key);
    if (!mounted) return;
    setState(() {
      _translationKey = picked.key;
      _translationMeta = picked;
    });
  }

  /// وضع كلمة-كلمة بيتكلم بصوت مين؟ بنسأل الخادم مرة، والجواب بيظهر في صف
  /// الإعدادات — عشان مفيش وضع بيطنّش اختيار القارئ من غير ما يقول.
  Future<void> _checkWordVoice() async {
    if (!wordByWordEnabled) {
      if (mounted) setState(() => _reciterHasWordTimings = null);
      return;
    }
    final has = await reciterHasWordTimings(defaultRecitatorId);
    if (!mounted) return;
    setState(() => _reciterHasWordTimings = has);
  }

  Future<void> _setVersePlayback(bool value) async {
    await _readingSettings.setVersePlaybackEnabled(value);
    if (!mounted) return;
    setState(() => versePlaybackEnabled = value);
  }

  Future<void> _setWordByWord(bool value) async {
    await _readingSettings.setWordByWordEnabled(value);
    if (!mounted) return;
    setState(() {
      wordByWordEnabled = value;
      _reciterHasWordTimings = null;
    });
    await _checkWordVoice();
  }

  /// قيمة صف الترجمة: اللغة · اسم المترجم/الناشر — زي ما المستخدم بيختار
  /// ترجمة، مش زي ما بيتدقق في رخصة. النسخة مكانها شاشة التفاصيل.
  /// الصف بيقول **بأي لغة أقرأ**، مش مين الناشر (قرار ١٦ ديسمبر ٢٠٢٦).
  /// الدار/المؤلف مكانهم شاشة المنتقي، لأنها هي اللي بتفرّق بين الإصدارات.
  /// ومن غير سطرين: الصف ٥٢ وسطر واحد.
  String get _translationValue {
    final meta = _translationMeta;
    if (meta == null) return 'بتتحمّل…';
    return translationLanguageAr(meta.language);
  }

  /// اسم شكل علامة المتابعة زي ما هو في التصميم (§١٩٫٢).
  String _highlightStyleName(VerseHighlightStyle style) => switch (style) {
        VerseHighlightStyle.color => 'لون الآية',
        VerseHighlightStyle.margin => 'هامش',
        VerseHighlightStyle.both => 'الاثنان',
      };

  /// سطر تحت صف تمييز الكلمة **بس** لما القارئ المختار مالوش توقيتات كلمات
  /// على الخادم، ساعتها التمييز بيمشي مع صوت الكلمة-كلمة الثابت — وده لازم
  /// يبان بدل ما يكتشفه أحمد في نص التلاوة.
  String? get _wordVoiceNote {
    if (!wordByWordEnabled) return null;
    if (_reciterHasWordTimings != false) return null;
    // سطرين بالظبط — الصف ٥٢dp والسطر التوضيحي مسموح له سطرين.
    return 'القارئ ده مالوش توقيتات كلمات، فالتمييز بيمشي مع الصوت.';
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
          _checkWordVoice();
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
                  // صفوف اختيار من لغة الأسطح.
                  for (final value in values)
                    SurfaceRow(
                      title: label(value),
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

  /// قيمة صف «مواقيت الصلاة»: المدينة الحالية ونوع التحديد.
  String get _locationValue {
    final settings = _prayerSettings;
    if (settings == null) return 'من المواقيت';
    final city = settings.city.nameAr;
    return settings.locationFromDevice ? '$city · تلقائي' : city;
  }

  /// مفاتيح أذان الصلوات الخمس — بتقرا من PrayerSettings مباشرة.
  List<Widget> _adhanRows(BuildContext context) {
    final settings = _prayerSettings;
    if (settings == null) return const <Widget>[];
    return <Widget>[
      for (final (index, name) in PrayerName.values.indexed)
        ListenableBuilder(
          listenable: settings,
          builder: (context, _) {
            final on = settings.enabled.contains(name);
            return Semantics(
              container: true,
              excludeSemantics: true,
              toggled: on,
              label: 'أذان ${name.arabic}',
              onTap: () => _setAdhan(name, !on),
              child: settingsTile(
                context,
                title: 'أذان ${name.arabic}',
                icon: Icons.notifications_active_outlined,
                // اللمس الحقيقي على الصف نفسه: `Semantics(onTap:)` بتخدم
                // قارئ الشاشة بس ومش بتستقبل دوسة إصبع.
                onTap: () => _setAdhan(name, !on),
                isLast: index == PrayerName.values.length - 1,
                child: MergeSemantics(
                  child: SizedBox(
                    height: 32,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: CupertinoSwitch(
                        value: on,
                        activeTrackColor: Theme.of(context).colorScheme.primary,
                        onChanged: (value) => _setAdhan(name, value),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
    ];
  }

  Future<void> _setAdhan(PrayerName name, bool value) async {
    final settings = _prayerSettings;
    if (settings == null) return;
    final scheduler =
        getIt.isRegistered<AdhanScheduler>() ? getIt<AdhanScheduler>() : null;
    final gateway = getIt.isRegistered<NotificationGateway>()
        ? getIt<NotificationGateway>()
        : null;
    await applyAdhanToggle(
      settings: settings,
      name: name,
      value: value,
      scheduler: scheduler,
      gateway: gateway,
    );
    if (mounted) setState(() {});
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
      // §٢٠: آخر صف لازم يقف كامل فوق الشريط العائم. المسافة = ارتفاع الشريط
      // + حافة الإيماءات + مسافة، مش رقم مكتوب، عشان تظبط على أي جهاز.
      padding: EdgeInsets.only(
        bottom: TarteelNavGeometry.contentBottomPadding(context),
      ),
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
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
            ),
            child: SurfaceGroup(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              children: [
                settingsValueRow(
                  context,
                  label: 'صوت الأذان',
                  icon: Icons.volume_up_outlined,
                  value: adhanSoundLabel(
                    fallbackName: _prayerSettings?.sound.arabic ?? 'أذان مكة',
                    resource: _prayerSettings?.sound.resource,
                  ),
                  onTap: _pickAdhanSound,
                ),
                settingsValueRow(
                  context,
                  label: 'مواقيت الصلاة',
                  icon: Icons.access_time,
                  value: _locationValue,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrayerTimesPage()),
                  ),
                ),
                // ١٧ ديسمبر ٢٠٢٦: أذان كل صلاة بقى له مفتاح هنا كمان.
                // **نفس** PrayerSettings ونفس applyAdhanToggle اللي شاشة
                // المواقيت بتستخدمهم — مفتاح واحد لكل قيمة.
                ..._adhanRows(context),

                // ---------- القراءة ----------
              ],
            ),
          ),
          _SectionTitle('القراءة'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
            ),
            child: SurfaceGroup(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              children: [
                // ١٧ ديسمبر ٢٠٢٦: سرعة التلاوة كان مدخلها الوحيد ورقة في
                // المشغّل — يعني المستخدم لازم يشغّل تلاوة عشان يغيّرها.
                // الصف بيفتح **نفس الورقة** ونفس الـnotifier
                // (`PlaybackSpeedSettings`)، فمفيش مفتاحين لقيمة واحدة.
                if (getIt.isRegistered<PlaybackSpeedSettings>())
                  ListenableBuilder(
                    listenable: getIt<PlaybackSpeedSettings>(),
                    builder: (context, _) {
                      final settings = getIt<PlaybackSpeedSettings>();
                      return settingsValueRow(
                        context,
                        label: 'سرعة التلاوة',
                        icon: Icons.speed,
                        value: settings.enabled
                            ? settings.speed.labelAr
                            : '${settings.speed.labelAr} (مقفولة)',
                        onTap: () => showModalBottomSheet<void>(
                          context: context,
                          builder: (_) => const PlaybackSpeedSheet(),
                        ),
                      );
                    },
                  ),
                Semantics(
                  container: true,
                  excludeSemantics: true,
                  toggled: versePlaybackEnabled,
                  label: 'تشغيل آية آية',
                  onTap: () => _setVersePlayback(!versePlaybackEnabled),
                  child: settingsTile(context,
                      title: 'تشغيل آية آية',
                      child: MergeSemantics(
                        child: SizedBox(
                          height: 32,
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: Semantics(
                              label: 'تشغيل آية آية',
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
                  container: true,
                  excludeSemantics: true,
                  toggled: wordByWordEnabled,
                  label: 'تمييز الكلمة أثناء التلاوة',
                  onTap: () => _setWordByWord(!wordByWordEnabled),
                  child: settingsTile(context,
                      title: 'تمييز الكلمة أثناء التلاوة',
                      icon: Icons.spellcheck,
                      subtitle: _wordVoiceNote,
                      child: MergeSemantics(
                        child: SizedBox(
                          height: 32,
                          child: FittedBox(
                            fit: BoxFit.contain,
                            child: Semantics(
                              label: 'تمييز الكلمة أثناء التلاوة',
                              toggled: wordByWordEnabled,
                              child: CupertinoSwitch(
                                value: wordByWordEnabled,
                                activeTrackColor:
                                    Theme.of(context).colorScheme.primary,
                                onChanged: _setWordByWord,
                              ),
                            ),
                          ),
                        ),
                      )),
                ),
                settingsValueRow(
                  context,
                  label: 'شكل علامة المتابعة',
                  icon: Icons.highlight_alt,
                  value: _highlightStyleName(verseHighlightStyle),
                  onTap: () => _openShapePicker<VerseHighlightStyle>(
                    title: 'شكل علامة المتابعة',
                    values: VerseHighlightStyle.values,
                    selected: verseHighlightStyle,
                    label: _highlightStyleName,
                    onPick: _setHighlightStyle,
                  ),
                ),
                settingsValueRow(
                  context,
                  label: 'الترجمة',
                  icon: Icons.translate,
                  value: _translationValue,
                  onTap: _pickTranslation,
                ),
                settingsValueRow(
                  context,
                  label: l10n.defaultReciter,
                  icon: Icons.record_voice_over_outlined,
                  value: reciterNameAr(recitations
                      .firstWhere((reciter) =>
                          reciter.id == (defaultRecitatorId)) // Mishari
                      .name),
                  onTap: openRecitatorsSetting,
                ),
                settingsValueRow(
                  context,
                  label: l10n.listShapeLabel,
                  icon: Icons.view_list_outlined,
                  value: listShapeName(l10n, viewShapes.listShape),
                  onTap: () => _openShapePicker<SurahListShape>(
                    title: l10n.listShapeLabel,
                    values: SurahListShape.values,
                    selected: viewShapes.listShape,
                    label: (shape) => listShapeName(l10n, shape),
                    onPick: viewShapes.setListShape,
                  ),
                ),
                settingsValueRow(
                  context,
                  label: l10n.playerShapeLabel,
                  icon: Icons.play_circle_outline,
                  value: playerShapeName(l10n, viewShapes.playerShape),
                  onTap: () => _openShapePicker<PlayerShape>(
                    title: l10n.playerShapeLabel,
                    values: PlayerShape.values,
                    selected: viewShapes.playerShape,
                    label: (shape) => playerShapeName(l10n, shape),
                    onPick: viewShapes.setPlayerShape,
                  ),
                ),
                Semantics(
                  container: true,
                  excludeSemantics: true,
                  button: true,
                  label: 'المتابعة للسورة اللي بعدها',
                  toggled: pageManager.autoNextNotifier.value,
                  onTap: () => setState(() => pageManager
                      .setAutoNext(!pageManager.autoNextNotifier.value)),
                  child: settingsTile(
                    context,
                    isLast: true,
                    title: 'المتابعة للسورة اللي بعدها',
                    child: MergeSemantics(
                      child: SizedBox(
                        height: 32,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: CupertinoSwitch(
                            value: pageManager.autoNextNotifier.value,
                            activeTrackColor:
                                Theme.of(context).colorScheme.primary,
                            onChanged: (value) =>
                                setState(() => pageManager.setAutoNext(value)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // ---------- التنبيهات ----------
              ],
            ),
          ),
          _SectionTitle('التنبيهات'),
          // ١٧ ديسمبر ٢٠٢٦: الشاشة كانت **بتقول** «الإشعارات مقفولة» في
          // سناك بار ومفيش قدام المستخدم زرار — يعرف إن فيه مشكلة ومش عارف
          // يعمل إيه. المكوّن `NotificationPermissionBanner` كان مكتوب
          // **ومحدش ركّبه**؛ هنا مكانه. بيفحص تاني لما المستخدم يرجع من
          // إعدادات النظام فيختفي لوحده أول ما الإذن يتفتح.
          const NotificationPermissionBanner(),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
            ),
            child: SurfaceGroup(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              children: [
                // تذكير الورد اليومي (٤): كان الكود موجود ومحدش بينده عليه.
                // «تذكير» مش «تدكير» — التصميم فيه خطأ مطبعي ومش بناخده.
                Semantics(
                  container: true,
                  excludeSemantics: true,
                  toggled: reminder.enabled,
                  label: 'تذكير الورد اليومي',
                  onTap: () => _toggleWirdReminder(!reminder.enabled),
                  // ١٦ ديسمبر ٢٠٢٦: كان `SwitchListTile` — صف Material بارتفاع
                  // متغيّر جوّه صفحة كلها صفوف ٥٢. بقى نفس الصف، والمفتاح في الآخر.
                  child: settingsTile(
                    context,
                    title: 'تذكير الورد اليومي',
                    icon: Icons.menu_book_outlined,
                    subtitle: reminder.enabled
                        ? 'كل يوم الساعة ${reminder.label}'
                        : 'متوقف · اختر وقت يناسبك',
                    onTap: () => _toggleWirdReminder(!reminder.enabled),
                    child: MergeSemantics(
                      child: SizedBox(
                        height: 32,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: CupertinoSwitch(
                            value: reminder.enabled,
                            activeTrackColor:
                                Theme.of(context).colorScheme.primary,
                            onChanged: _toggleWirdReminder,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (reminder.enabled)
                  Semantics(
                    button: true,
                    excludeSemantics: true,
                    label: 'وقت تذكير الورد',
                    child: InkWell(
                      onTap: _pickWirdTime,
                      child: settingsTile(
                        context,
                        title: 'وقت التذكير',
                        icon: Icons.schedule_outlined,
                        child: const DrillChevron(),
                      ),
                    ),
                  ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'التذكيرات',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const RemindersPage()),
                    ),
                    child: settingsTile(context,
                        title: 'تذكيرات المواعيد',
                        icon: Icons.alarm_outlined,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: l10n.downloads,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const DownloadsPage()),
                    ),
                    child: settingsTile(context,
                        isLast: true,
                        title: l10n.downloads,
                        icon: Icons.download_outlined,
                        child: const DrillChevron()),
                  ),
                ),

                // ---------- الموقع ----------
              ],
            ),
          ),
          _SectionTitle('الموقع'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
            ),
            child: SurfaceGroup(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              children: [
                // قيمة وسهم زي كل صف بيفتح اختيار: الصف اللي بينتهي بقيمة لوحدها
                // بيبان زي عنوان ثابت (قاعدة ١٥ ديسمبر ٢٠٢٦).
                settingsValueRow(
                  context,
                  isLast: true,
                  label: 'الموقع',
                  icon: Icons.place_outlined,
                  value: _prayerSettings?.city.nameAr ?? 'من المواقيت',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrayerTimesPage()),
                  ),
                ),

                // ---------- المحتوى ----------
              ],
            ),
          ),
          _SectionTitle('المحتوى'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
            ),
            child: SurfaceGroup(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              children: [
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'الختمة',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const KhatmaPage()),
                    ),
                    child: settingsTile(context,
                        title: 'الختمة',
                        icon: Icons.flag_outlined,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'الأذكار',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AzkarPage()),
                    ),
                    child: settingsTile(context,
                        title: 'الأذكار',
                        icon: Icons.auto_stories,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: l10n.tasbih,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => TasbihScreenB(
                          // **القراءة كمان، مش الكتابة بس:** الشاشة كانت
                          // بتبدأ من صفر دايمًا لأن محدش كان بيقرا المخزَّن
                          // عند الفتح. دلوقتي بتحمّل العدّ والهدف والذكر
                          // المحفوظين.
                          load: () async {
                            final saved = await SharedPrefs.getTasbih();
                            return SbTasbihData(
                              adhkar: kTasbihAdhkar,
                              count: saved?.count ?? 0,
                              target: saved?.target ?? 33,
                              dhikrIndex: saved?.dhikrIndex ?? 0,
                              cycles: saved?.cycles ?? 0,
                            );
                          },
                          // **الحفظ مع كل تسبيحة**، مش عند الخروج: النظام
                          // ممكن يقتل التطبيق في أي لحظة. الهدف والدورات
                          // بيتقروا من المخزَّن بدل ما الرقم الحالي يتحط
                          // مكانهم (كان بيكتب `target: count` فيصفّر الهدف
                          // ويحوّل العدّاد لعدّاد بلا هدف).
                          onCountChanged: (count, target, dhikrIndex) async {
                            final saved = await SharedPrefs.getTasbih();
                            await SharedPrefs.setTasbih(
                              count: count,
                              target: target,
                              cycles: saved?.cycles ?? 0,
                              dhikrIndex: dhikrIndex,
                            );
                          },
                          onSave: (count, dhikrIndex) async {
                            final saved = await SharedPrefs.getTasbih();
                            await SharedPrefs.setTasbih(
                              count: count,
                              target: saved?.target ?? 33,
                              cycles: saved?.cycles ?? 0,
                              dhikrIndex: dhikrIndex,
                            );
                          },
                        ),
                      ),
                    ),
                    child: settingsTile(context,
                        title: l10n.tasbih,
                        icon: Icons.circle_outlined,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'أسماء الله الحسنى',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AsmaAllahScreenB()),
                    ),
                    child: settingsTile(context,
                        title: 'أسماء الله الحسنى',
                        icon: Icons.auto_awesome_outlined,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'الأحاديث',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HadithScreenB()),
                    ),
                    child: settingsTile(context,
                        title: 'الأحاديث',
                        icon: Icons.menu_book_outlined,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'إذاعات القرآن',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const RadioScreenB()),
                    ),
                    child: settingsTile(context,
                        title: 'إذاعات القرآن',
                        icon: Icons.radio,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'تلاوات مرئية',
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => VideosScreenB(
                          // بند «زرار ميت» (٢٤ ديسمبر ٢٠٢٦): البطاقة كانت
                          // بتتبني بلا onTap لأن الشاشة كانت بتتفتح بلا
                          // كولباكات — الدوسة على تلاوة مكنتش بتعمل حاجة.
                          onOpen: (video) => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TilawaVideoPage(video: video),
                            ),
                          ),
                        ),
                      ),
                    ),
                    child: settingsTile(context,
                        title: 'تلاوات مرئية',
                        icon: Icons.ondemand_video_outlined,
                        child: const DrillChevron()),
                  ),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: 'الودجت',
                  child: InkWell(
                    onTap: () => showWidgetDialog(context),
                    child: settingsTile(context,
                        isLast: true,
                        title: 'الودجت',
                        icon: Icons.widgets_outlined,
                        child: const DrillChevron()),
                  ),
                ),

                // ---------- عن التطبيق ----------
              ],
            ),
          ),
          _SectionTitle('عن التطبيق'),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: TarteelTokens.spaceLg,
            ),
            child: SurfaceGroup(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              children: [
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: l10n.shareApp,
                  child: InkWell(
                      onTap: () => _shareHandler(context),
                      child: settingsTile(context,
                          title: l10n.shareApp,
                          icon: Icons.share,
                          child: const DrillChevron())),
                ),
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: l10n.aboutApp,
                  child: InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AboutScreenB()),
                    ),
                    child: settingsTile(context,
                        isLast: true,
                        title: l10n.aboutApp,
                        icon: Icons.info_outline,
                        child: const DrillChevron()),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// صف بقيمة وسهم (سبِك v6 §313): القيمة ١٢sp بلون النص الثانوي، وسهم ١٣dp
/// بشفافية ٢٨٪ على يسار الصف. الصف اللي بيفتح اختيار من غير سهم بيبان
/// كأنه عنوان ثابت.
Widget settingsValueRow(
  BuildContext context, {
  required String label,
  required String value,
  required VoidCallback onTap,
  IconData? icon,
  bool isLast = false,
}) {
  return Semantics(
    container: true,
    excludeSemantics: true,
    button: true,
    label: '$label، $value',
    onTap: onTap,
    // الصف نفسه `SurfaceRow` فهو اللي بيستقبل اللمس (كان `InkWell` برة الصف
    // والصف شكله زرار مش بيدوس).
    child: settingsTile(
      context,
      title: label,
      icon: icon,
      onTap: onTap,
      isLast: isLast,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // القيمة الطويلة (اسم ناشر أجنبي مثلًا) بتقصّر بـellipsis بدل ما
          // الصف يفيض على ٣٩٠ عرض.
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                color: context.tarteelPalette.secondaryText,
              ),
            ),
          ),
          const SizedBox(width: TarteelTokens.spaceXs),
          const DrillChevron(),
        ],
      ),
    ),
  );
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
      // لغة الأسطح: رأس القسم ١٠٫٥/٧٠٠ خافت، من غير خط ومن غير أيقونة.
      // كان ١٤/٧٠٠ بخط العناوين، فالعنوان الفرعي كان بينافس عنوان الصفحة.
      child: SurfaceSectionHeader(title: title),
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
        border: Border.all(color: context.hair),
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
                  fontSize: 11,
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

/// صف إعداد واحد — نفس صف التطبيق كله: ٥٢dp + قرص ٢٧ + خط ١.
///
/// ١٦ ديسمبر ٢٠٢٦: الصف بقى `SurfaceRow` مش `Padding` + `Row` محلي. السبب
/// إن الصف المحلي كان بيكبر مع السطر التوضيحي (٣ سطور = ٦٨dp) فبياكل الصف
/// اللي بعده، وكان من غير قرص ومن غير فاصل. دلوقتي العنوان سطر واحد
/// بـellipsis والسطر التوضيحي سطرين بحد أقصى، زي المواقيت بالحرف.
///
/// `isLast` هو الفاصل الوحيد المسموح: آخر صف في `SurfaceGroup` بيتنادى
/// بـ`isLast: true` فما يبقاش فيه خط مضاعف عند حد المجموعة.
Widget settingsTile(
  BuildContext context, {
  required String title,
  String? subtitle,
  Widget? child,
  IconData? icon,
  VoidCallback? onTap,
  bool isLast = false,
}) {
  final palette = context.tarteelPalette;
  return SurfaceRow(
    title: title,
    subtitle: subtitle,
    leading: icon == null ? null : Icon(icon, size: 17, color: palette.accent),
    trailing: child,
    onTap: onTap,
    drawDivider: !isLast,
  );
}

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
              // ٢٠ ديسمبر ٢٠٢٦: خطوة واحدة بدل تعليمات بره التطبيق.
              final pinned = await bridge.requestPin();
              if (!dialogContext.mounted) return;
              Navigator.of(dialogContext).pop();
              if (!context.mounted) return;
              if (!pinned) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('اللانشر مش بيدعم الإضافة من هنا — '
                      'أضِفه من شاشة الهوم: ضغط مطوّل ثم الودجت ثم ترتيل.'),
                ));
              }
            },
            child: const Text('أضف الودجت للشاشة'),
          ),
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

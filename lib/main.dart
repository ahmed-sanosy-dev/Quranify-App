import 'dart:async';
import 'dart:developer' as developer;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:google_nav_bar/google_nav_bar.dart';

import 'package:provider/provider.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/notification_permission.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';

import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/pages/settings_page.dart';
import 'package:quran_fi/pages/surahs_page.dart';
import 'package:quran_fi/services/in_app_tour_target.dart';
import 'package:quran_fi/services/api.dart';
import 'package:quran_fi/services/surah_search.dart';
import 'package:quran_fi/services/boot.dart';
import 'package:quran_fi/services/reminder_boot.dart';
import 'package:quran_fi/services/home_widget.dart';
import 'package:quran_fi/services/playback_speed.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/deferred_audio_handler.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/shared_prefs.dart';
import 'package:quran_fi/services/startup_tasks.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';

/// مفتاح التنقّل: الودجت بيفتح على آية معيّنة، والفتح ده مش جاي من شجرة
/// الواجهة (مفيش `context`)، فبنستخدم المفتاح.
final GlobalKey<NavigatorState> tarteelNavigatorKey =
    GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // FR: فتح التطبيق لا ينتظر خدمة الصوت إطلاقًا. انظر lib/services/boot.dart
  // وlib/services/deferred_audio_handler.dart (عيب «تجمد المشغل» ١٠ ديسمبر ٢٠٢٦).
  final audioHandler = DeferredAudioHandler();
  await setupServiceLocator(audioHandler: audioHandler);
  // الودجت: بنكتب محتواه هنا **قبل** `runApp` وبانتظار النتيجة. عيب
  // (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): كان بيتنادى جوه `addPostFrameCallback`
  // وسط مهام تانية، وما وصلش للـprefs خالص (`tarteel_widget.xml` مش موجود)،
  // فالودجت فضل على النص الافتراضي والدوس ما لقاش سورة/آية.
  await publishWidgetPayload();
  // الآية اللي المستخدم داس عليها في الودجت: بتتقرا **قبل** بناء الواجهة،
  // فالقيمة جاهزة والواجهة تتبني عليها من أول إطار (مفيش انتظار لمفتاح تنقّل).
  final initialWidgetVerse = await takePendingWidgetVerse();
  // مواقيت الصلاة تُحسب بالتوقيت المحلي، فنضبط منطقة الجهاز مرة واحدة.
  await PrayerCalculator.configureTimeZone();
  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ChangeNotifierProvider(create: (_) => ViewShapeProvider()..load()),
    ],
    child: MyApp(initialWidgetVerse: initialWidgetVerse),
  ));

  // ضغطة على الودجت والتطبيق حي: الـnative بينادي `onWidgetVerse` من
  // `onNewIntent`، فبنفتح صفحة القراءة على طول بدل ما نستنى `resumed`.
  HomeWidgetBridge().listenForWidgetVerse(onVerse: openPendingWidgetVerse);

  // التهيئة في الخلفية بعد أول إطار: الشاشة ظاهرة بالفعل.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    // كل مهمة معزولة: أي واحدة بترمي (حتى متزامنة) ما بتمنعش اللي بعدها.
    // عيب ١٢ ديسمبر ٢٠٢٦: تحديث الودجت كان آخر المهام وما وصلش خالص.
    // الودجت الأول لأنه أرخص مهمة وأكتر حاجة المستخدم بيشوفها.
    startSafely(openPendingWidgetVerse, name: 'widget-verse');
    // ودجت المواقيت: الصلاة الجاية ووقتها والعدّاد والتاريخ الهجري.
    startSafely(publishWidgetPrayer, name: 'widget-prayer');
    startSafely(() => bootAudioInBackground(audioHandler), name: 'audio-boot');
    // عيب R4-٣: تذكيرات المناسبات الهجرية بتُجدول مرة واحدة وتختفي. بنعيد
    // جدولتها عند كل فتح (من غير ما نمسح إشعارات تانية زي الأذان).
    startSafely(resyncHijriRemindersOnStartup, name: 'hijri-reminders');
    // R3-٢: الأذان بيتجدول ٧ أيام، وبنعيده عند كل فتح.
    startSafely(resyncAdhanOnStartup, name: 'adhan-resync');
    startSafely(resyncWirdReminderOnStartup, name: 'wird-reminder');
    // إذن الإشعارات: يتطلب مرة واحدة عند أول فتح، قبل كده كان بيتطلب بس عند
    // تفعيل أذان صلاة، فاللي ما لمسش المواقيت عمره ما شافه.
    startSafely(_requestNotificationPermissionOnce, name: 'notification-permission');
    // سرعة التلاوة: تحميل المحفوظ وربطه بمشغّل التلاوة وحده (من غير ربط
    // ده الإعداد بيتحفظ ويتعرض ومفيش أي أثر على الصوت).
    startSafely(_initPlaybackSpeed, name: 'playback-speed');
  });

  // Set preferred orientations for the app
  SystemChrome.setPreferredOrientations(
      [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
}

/// يطلب إذن الإشعارات مرة واحدة في عمر التطبيق (أول فتح).
Future<void> _requestNotificationPermissionOnce() async {
  if (!getIt.isRegistered<NotificationGateway>()) return;
  try {
    await NotificationPermissionGate()
        .maybeRequest(getIt<NotificationGateway>());
  } catch (_) {
    // فشل الطلب ما يمنعش فتح التطبيق؛ البانر في الرئيسية بيقول للمستخدم الحالة.
  }
}

/// يحمّل سرعة التلاوة المحفوظة ويطبّقها على مشغّل التلاوة وحده.
///
/// المعالج ممكن يكون `DeferredAudioHandler` لسه بيتهيّأ، والنداء بيتحفظ
/// ويتنفّذ أول ما يجهز، فالسرعة بتتطبق من أول تشغيل.
Future<void> _initPlaybackSpeed() async {
  try {
    final handler = getIt<AudioHandler>();
    await initPlaybackSpeed(
      settings: getIt<PlaybackSpeedSettings>(),
      sink: handler is RecitationSpeedSink
          ? handler as RecitationSpeedSink
          : null,
    );
  } catch (_) {
    // فشل تحميل السرعة ما يمنعش فتح التطبيق.
  }
}

/// يقرا الآية المستنية من الودجت **قبل** `runApp`.
///
/// عيب (١٣ ديسمبر ٢٠٢٦، قياس المحاكي على `bf61876`): السورة والآية وصلوا للـnative
/// (`click intent surah=94 ayah=6`) والتطبيق فتح على الرئيسية. القراءة هنا
/// بتتم قبل بناء الواجهة، والنتيجة بتتبني مع الـNavigator نفسه في
/// `tarteelInitialPages`، فمفيش اعتماد على توقيت أول إطار.
Future<WidgetVerseTarget?> takePendingWidgetVerse({
  HomeWidgetBridge? bridge,
  Duration timeout = const Duration(seconds: 3),
}) async {
  try {
    final target = await (bridge ?? HomeWidgetBridge())
        .takePendingVerse()
        .timeout(timeout);
    developer.log('widget verse pending(boot)=${target?.surah}:${target?.ayah}',
        name: 'tarteel.widget');
    return target;
  } on TimeoutException catch (error) {
    developer.log('widget verse boot read timed out: $error',
        name: 'tarteel.widget');
    return null;
  } catch (error) {
    developer.log('widget verse boot read failed: $error',
        name: 'tarteel.widget');
    return null;
  }
}

/// صفحات التنقّل الأولى: الرئيسية، وتحتها صفحة القراءة لو الودجت بعت آية.
///
/// الصفحة بتتبني مع الـNavigator (مش `push` بعد أول إطار)، فما فيش لحظة يكون
/// فيها مفتاح التنقّل لسه ما اتعلّقش.
List<Widget> tarteelInitialPages(WidgetVerseTarget? target) => <Widget>[
      const MyHomePage(),
      if (target != null)
        MushafPage(initialSurah: target.surah, initialAyah: target.ayah),
    ];

/// يفتح صفحة القراءة على الآية اللي المستخدم داس عليها في الودجت.
///
/// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): الودجت كان بيفتح التطبيق على شاشته
/// الافتراضية («الختمة») لأن الـintent ما كانش شايل سورة ولا آية. دلوقتي
/// الـintent بيشيلهم، والتطبيق بيقراهم مرة واحدة ويفتح عليهم.
Future<void> openPendingWidgetVerse({
  HomeWidgetBridge? bridge,
  GlobalKey<NavigatorState>? navigatorKey,
  Duration retry = const Duration(milliseconds: 300),
}) async {
  final target = await (bridge ?? HomeWidgetBridge()).takePendingVerse();
  developer.log('widget verse pending=${target?.surah}:${target?.ayah}',
      name: 'tarteel.widget');
  if (target == null) return;
  final key = navigatorKey ?? tarteelNavigatorKey;
  var nav = key.currentState;
  // أول لحظة بعد `runApp` المفتاح ممكن يكون لسه ما اتعلّقش.
  for (var attempt = 0; attempt < 5 && nav == null; attempt++) {
    await Future<void>.delayed(retry);
    nav = key.currentState;
  }
  developer.log('widget verse nav ready=${nav != null}',
      name: 'tarteel.widget');
  if (nav == null) return;
  // مش بنستنى قفل الصفحة: `push` بيرجع لما المستخدم يرجع، وإحنا محتاجين
  // الدالة ترجع على طول.
  unawaited(nav.push(
    MaterialPageRoute<void>(
      builder: (_) => MushafPage(
        initialSurah: target.surah,
        initialAyah: target.ayah,
      ),
    ),
  ));
}

/// قياس الجولة في الاختبارات: آخر عدد مفاتيح جاهزة، وعدد خطوات الجولة اللي
/// بدأت فعلًا. القيمة -1 يعني «ما اتقاسش».
int debugTourReadyCount = -1;
int debugTourSteps = -1;

/// الجولة بتظهر مرة واحدة في عمر التطبيق. من غير الحاجز ده، إعادة بناء
/// MyApp (تحميل الثيم/الإعدادات) بتعمل State جديد لـMyHomePage، فيبدأ
/// initState جولة تانية فوق الأولى — و«تخطي» بتقفل واحدة وتسيب التانية.
bool _tourStartedThisRun = false;

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.initialWidgetVerse});

  /// آية مستنية من الودجت اتقرأت قبل `runApp`: بتفتح مع أول إطار.
  final WidgetVerseTarget? initialWidgetVerse;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey = GlobalKey();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // التطبيق كان فاتح والمستخدم داس على الودجت: الـactivity بترجع للمقدمة
    // بـintent جديد، فبنشوف لو فيه آية مستنية.
    if (state == AppLifecycleState.resumed) unawaited(openPendingWidgetVerse());
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // جولة جديدة لكل تشغيل جديد للتطبيق (وفي الاختبارات: لكل pumpWidget).
    _tourStartedThisRun = false;
    getIt<PageManager>().init();
    getIt<PageManager>().playbackErrorNotifier.addListener(_showPlaybackError);
    getIt<PageManager>().userNoticeNotifier.addListener(_showUserNotice);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    getIt<PageManager>()
        .playbackErrorNotifier
        .removeListener(_showPlaybackError);
    getIt<PageManager>().userNoticeNotifier.removeListener(_showUserNotice);
    super.dispose();
  }

  /// R2: رسالة قصيرة بلا زرار (زي «إنت في أول سورة») بدل سكوت.
  void _showUserNotice() {
    final notice = getIt<PageManager>().userNoticeNotifier.value;
    final messengerContext = _messengerKey.currentContext;
    if (notice == null || messengerContext == null) return;
    _messengerKey.currentState?.showSnackBar(SnackBar(
      content: Text(notice),
      duration: const Duration(seconds: 3),
    ));
    getIt<PageManager>().userNoticeNotifier.value = null;
  }

  /// FR-20: رسالة خطأ عربية بدل استثناء خام.
  void _showPlaybackError() {
    final kind = getIt<PageManager>().playbackErrorNotifier.value;
    final messengerContext = _messengerKey.currentContext;
    if (kind == null || messengerContext == null) return;
    final l10n = AppLocalizations.of(messengerContext);
    final message = switch (kind) {
      ApiErrorKind.network => l10n.errorNetwork,
      ApiErrorKind.notFound => l10n.errorNotFound,
      ApiErrorKind.server => l10n.errorServer,
      ApiErrorKind.parse => l10n.errorUnknown,
    };
    // R2: رسالة عربية + زرار «جرّب تاني» بيعيد نفس العملية اللي فشلت.
    _messengerKey.currentState?.showSnackBar(SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: l10n.retry,
        onPressed: () => getIt<PageManager>().retryLastAction(),
      ),
    ));
    getIt<PageManager>().playbackErrorNotifier.value = null;
  }

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    Provider.of<ThemeProvider>(context).init();

    return MaterialApp(
      scaffoldMessengerKey: _messengerKey,
      navigatorKey: tarteelNavigatorKey,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: Provider.of<ThemeProvider>(context).themeData,
      // الرئيسية مسجّلة كمسار، والودجت بيضيف صفحة القراءة فوقها عند الحاجة.
      routes: <String, WidgetBuilder>{
        '/': (_) => const MyHomePage(),
      },
      onGenerateInitialRoutes: (initialRoute) {
        final pages = tarteelInitialPages(widget.initialWidgetVerse);
        return <Route<void>>[
          for (var i = 0; i < pages.length; i++)
            MaterialPageRoute<void>(
              builder: (_) => pages[i],
              settings: RouteSettings(
                name: i == 0 ? '/' : '/widget-verse',
              ),
            ),
        ];
      },
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final pageManager = getIt<PageManager>();
  late List<Surah> surahs;
  late List<Surah> filteredSurahs;
  int pageIndex = 1;
  bool isListView = true;
  bool isChooseMode = false;
  final List<Surah> choosedSurahs = [];

  @override
  void dispose() {
    pageManager.favoritesNotifier.removeListener(_syncFavoritesList);
    _tourTimer?.cancel();

    super.dispose();
  }

  final surahPageKey = GlobalKey();
  final searchIconKey = GlobalKey();
  final changeViewKey = GlobalKey();

  /// R1-٣ (١١ ديسمبر ٢٠٢٦): الحلقة التعريفية كانت بتفتح بأهداف بعضها لسه
  /// ما اترسمش (مفتاح من غير `currentContext`)، فكل تشغيل كان بيطبع في
  /// الكونسول: `FormatException: It was not possible to obtain target
  /// position (null)` — المصدر `tutorial_coach_mark` نفسه، مش حفظ موضع
  /// القراءة. دلوقتي بنمرر الأهداف المرسومة بس، ولو مفيش ولا هدف بنقفل
  /// الحلقة نهائي بدل ما نعيد المحاولة كل تشغيل.
  /// المتحكم اللي الحلقة بتديه لبناء محتوى الخطوات؛ بنستخدمه عشان الضغط
  /// على التعتيم يقدّم الخطوة بدل ما يبلوك.
  TutorialCoachMarkController? _tourController;

  /// R3 (١١ ديسمبر ٢٠٢٦): مستخدم جديد كان بيدخل على شاشة معتّمة بلا «تخطي»
  /// وأي ضغطة برة الهدف ممنوعة، فما كانش يقدر يوصل للإعدادات. الإصلاح:
  ///   • «تخطي» ظاهر في كل خطوة.
  ///   • الضغط على التعتيم يقدّم الخطوة.
  ///   • بنستنى أول هدف يترسم بدل ما نبدأ من الخطوة التانية.
  /// مؤقّت الانتظار قبل عرض الحلقة؛ بيتلغي مع الشاشة عشان ما يفضلش شغال
  /// بعد ما التطبيق يقفل (اختبار r1_tour_targets كان بيفشل بسبب ده).
  Timer? _tourTimer;
  int _tourTicks = 0;

  /// مفتاح «جاهز» = مرسوم وله حجم فعلي، مش مجرد `currentContext != null`.
  bool _targetReady(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx == null) return false;
    final box = ctx.findRenderObject();
    return box is RenderBox &&
        box.hasSize &&
        box.size.width > 0 &&
        box.size.height > 0;
  }

  int _readyTargetCount() {
    var ready = 0;
    for (final entry in <String, GlobalKey>{
      'أيقونة السور': surahPageKey,
      'شكل العرض': changeViewKey,
      'البحث': searchIconKey,
    }.entries) {
      final isReady = _targetReady(entry.value);
      if (isReady) ready++;
    }
    debugTourReadyCount = ready;
    return ready;
  }

  /// R5 (١١ ديسمبر ٢٠٢٦): الانتظار بقى على الحدث مش على مؤقّت.
  ///
  /// قبل كده كان ١٢ محاولة × ٤٠٠ ملي = عدّاد وقت أعمى؛ لو المفاتيح ما
  /// اترسمتش في ٥ ثواني مش هتترسم في ١٠. دلوقتي كل تِك بيسأل الشجرة عن
  /// جاهزية المفاتيح التلاتة، وأول ما التلاتة يبقوا جاهزين الجولة تبدأ
  /// بخطواتها التلاتة. السقف (٥ ثواني) مش عشان «نستنى أكتر» — عشان ما
  /// نمنعش الجولة خالص لو هدف مش بيترسم أبدًا في البيئة دي.
  void _showInAppTour() {
    if (_tourStartedThisRun) return;
    _tourTimer?.cancel();
    _tourTicks = 0;
    var lastReady = -1;
    _tourTimer = Timer.periodic(const Duration(milliseconds: 200), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      _tourTicks++;
      final ready = _readyTargetCount();
      if (ready != lastReady) {
        lastReady = ready;
      }
      if (ready == 3) {
        timer.cancel();
        _startTour();
        return;
      }
      if (_tourTicks >= 25) {
        // السقف شبكة أمان للاختبار فقط. في التطبيق الحقيقي المفاتيح التلاتة
        // بتترسم في أقل من ثانية، فظهور السطر ده في قياس أندرويد/ويب معناه
        // إن خطوة من التلاتة مش بترسم أبدًا — عيب حقيقي مش انتظار.
        timer.cancel();
        _startTour();
      }
    });
  }

  void _startTour() {
    if (!mounted) return;
    final all = surahsTargetsPage(
        context: context,
        surahIconKey: surahPageKey,
        changeViewKey: changeViewKey,
        searchIconKey: searchIconKey,
        onController: (controller) => _tourController = controller,
        // الهدف في النص السفلي → المحتوى فوقه، وإلا تحت.
        alignFor: (key) {
          final box = key.currentContext?.findRenderObject();
          if (box is! RenderBox || !box.hasSize) return ContentAlign.bottom;
          final top = box.localToGlobal(Offset.zero).dy;
          final height = MediaQuery.of(context).size.height;
          return top > height * 0.45 ? ContentAlign.top : ContentAlign.bottom;
        });
    final targets = positionedTourTargets(attachedTourTargets(all));
    if (targets.isEmpty) {
      SharedPrefs.setIsFirstTime(false);
      return;
    }
    debugTourSteps = targets.length;
    _tourStartedThisRun = true;
    TutorialCoachMark(
      targets: targets,
      colorShadow: TarteelTokens.dark.background,
      paddingFocus: 10,
      hideSkip: true,
      // «تخطي» كان ملزوق فوق أيقونات الـAppBar في أول تشغيل (R5).
      alignSkip: Alignment.bottomCenter,
      opacityShadow: 0.8,
      // زر التخطي الافتراضي للحزمة هو الوحيد القابل للضغط (هي بتلف
      // skipWidget في IgnorePointer)، فبنعرّب نصه بدل ما نستبدله.
      textSkip: 'تخطي',
      textStyleSkip: TextStyle(
        fontFamily: TarteelTokens.bodyFontFamily,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: TarteelTokens.dark.accent,
      ),
      onClickOverlay: (_) => _tourController?.next(),
      onFinish: () => SharedPrefs.setIsFirstTime(false),
      onSkip: () {
        SharedPrefs.setIsFirstTime(false);
        return true;
      },
    ).show(context: context);
  }

  @override
  void initState() {
    super.initState();
    surahs = pageManager.surahs;
    filteredSurahs = surahs;
    pageManager.favoritesNotifier.addListener(_syncFavoritesList);
    // مفتاح بناء للمحاكي/اللقطات فقط: بيقفل الحلقة التعريفية نهائيًا عشان
    // أدوات القياس تقدر توصل للشجرة. الافتراضي false، والتطبيق العادي ما
    // بيتأثرش (الحلقة بتظهر زي ما هي من غير المفتاح).
    const skipOnboarding = bool.fromEnvironment('TARTEEL_SKIP_ONBOARDING');
    SharedPrefs.getIsFirstTime().then(
      (isFirstTime) {
        if (skipOnboarding) {
          SharedPrefs.setIsFirstTime(false);
          return;
        }
        if (isFirstTime) {
          _showInAppTour();
        }
      },
    );
  }

  /// R3: «أزل من المفضلة» جوه شاشة المفضلة كان بيحفظ الحالة ويسب الصف مكانه
  /// لحد reload، لأن `filteredSurahs` كانت لقطة مش بتتحدّث مع التغيير.
  void _syncFavoritesList() {
    if (!mounted || pageIndex != 0) return;
    setState(() {
      filteredSurahs = List<Surah>.from(pageManager.favoritesNotifier.value)
        ..sort((a, b) => a.id.compareTo(b.id));
    });
  }

  /// اختيار تبويب من الشريط (لمس) أو من قارئ الشاشة (نفس المسار).
  void _selectTabIndex(int value) {
    setState(() {
      pageIndex = value;
      if (value == 0) {
        filteredSurahs = List<Surah>.from(pageManager.favoritesNotifier.value)
          ..sort((a, b) => a.id.compareTo(b.id));
      } else if (value == 1) {
        filteredSurahs = surahs;
      }
    });
  }

  bool handlePop(bool isChooseMode) {
    if (isChooseMode) {
      pageManager.switchChooseMode();
    }
    return false;
  }

  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ValueListenableBuilder(
        valueListenable: pageManager.isChooseMode,
        builder: (_, isChooseMode, __) => PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) =>
                  handlePop(isChooseMode),
              child: Scaffold(
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  bottomNavigationBar: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 5, 20, 15),
                    child: Stack(
                      children: [
                        // R6/المحاكي: GNav بيرسم التبويبات بنفسه والنص بيبقى
                        // عرض صفر للتبويب غير المحدد، فمفيش أي تبويب بيوصل
                        // لشجرة الإتاحة — قارئ الشاشة مش قادر يفتح غير الرئيسية.
                        // الحل: طبقة Semantics شفافة فوق كل تبويب.
                        ExcludeSemantics(
                          child: GNav(
                              selectedIndex: pageIndex,
                              padding: const EdgeInsets.all(16),
                              tabBackgroundColor:
                                  Theme.of(context).colorScheme.secondary,
                              onTabChange: _selectTabIndex,
                              gap: 8,
                              tabs: [
                                GButton(
                                    icon: Icons.favorite_border,
                                    text: l10n.tabFavorites),
                                GButton(icon: Icons.home, text: l10n.tabListen),
                                GButton(
                                    icon: Icons.settings,
                                    text: l10n.tabSettings),
                              ]),
                        ),
                        Positioned.fill(
                          child: Row(
                            children: [
                              for (final entry in <(String, IconData)>[
                                (l10n.tabFavorites, Icons.favorite_border),
                                (l10n.tabListen, Icons.home),
                                (l10n.tabSettings, Icons.settings),
                              ].indexed)
                                Expanded(
                                  // GestureDetector عشان الضغطة توصل للتبويب
                                  // مهما كانت طبقة GNav تحت: قبل كده الطبقة
                                  // كانت Semantics بس، والضغطة كانت بتتبلع
                                  // (المحاكي: التاب بيتقري و«يتضغط» والشاشة
                                  // ما بتتغيّرش).
                                  // الترتيب مهم: Semantics برة وGestureDetector
                                  // جوّه بـexcludeFromSemantics. العكس بيسيب
                                  // عقدة لمس بدون اسم فوق العقدة المسمّاة.
                                  child: Semantics(
                                    container: true,
                                    button: true,
                                    selected: pageIndex == entry.$1,
                                    label: entry.$2.$1,
                                    onTap: () => _selectTabIndex(entry.$1),
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      excludeFromSemantics: true,
                                      onTap: () => _selectTabIndex(entry.$1),
                                      child: const SizedBox.expand(),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  appBar: pageIndex == 2
                      ? AppBar(
                          title: Text(l10n.tabSettings),
                        )
                      : isChooseMode
                          ? chooseModeAppBar()
                          : defaultAppBar(),
                  body: pageIndex == 2
                      ? const SettingsPage()
                      : SurahsPage(
                          surahIconKey: surahPageKey,
                          surahs: filteredSurahs,
                          isFavoritesPage: (pageIndex == 0),
                          isListView: isListView,
                          isSearching: _isSearching,
                        )),
            ));
  }

  PreferredSizeWidget? chooseModeAppBar() => AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: pageManager.switchChooseMode,
        ),
        actions: [
          IconButton(
              onPressed: () {
                final chosenSurahsCount =
                    pageManager.choosedSurahs.value.length;
                pageManager.addChosenSurahs();
                pageManager.switchChooseMode();
                showSnackBar(
                    context,
                    AppLocalizations.of(context)
                        .addedToPlaylist(chosenSurahsCount));
              },
              icon: const Icon(Icons.playlist_add)),
          IconButton(
              onPressed: () {
                pageManager.addChosenSurahsToFavorites();
                pageManager.switchChooseMode();
              },
              icon: const Icon(Icons.favorite_border)),
        ],
      );

  AppBar defaultAppBar() => AppBar(
        title: _isSearching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: AppLocalizations.of(context).searchHint,
                  border: InputBorder.none,
                ),
                onChanged: (query) {
                  final favorites = pageManager.favoritesNotifier.value;
                  favorites.sort((a, b) => a.id.compareTo(b.id));

                  // Handle search query here
                  setState(() {
                    // checks if the user is on favorites or home page
                    final listToSearchIn = pageIndex == 0 ? favorites : surahs;
                    if (query != "") {
                      filteredSurahs = listToSearchIn
                          .where((element) => surahMatchesQuery(element, query))
                          .toList();
                    } else {
                      filteredSurahs = pageIndex == 0 ? favorites : surahs;
                    }
                  });
                },
              )
            : (pageIndex == 0
                ? Text(AppLocalizations.of(context).tabFavorites)
                : const Icon(Icons.home_outlined)),
        actions: [
          // م د خ ل   ا ل م ص ح ف   ا ل ن ص ي (FR-26)
          IconButton(
              tooltip: 'المصحف',
              onPressed: () => Navigator.push(
                    context,
                    PageRouteBuilder<void>(
                      transitionDuration: TarteelTokens.motion,
                      reverseTransitionDuration: TarteelTokens.motion,
                      pageBuilder: (context, animation, secondaryAnimation) =>
                          const MushafPage(),
                      transitionsBuilder:
                          (context, animation, secondaryAnimation, child) =>
                              FadeTransition(
                        opacity: CurvedAnimation(
                          parent: animation,
                          curve: TarteelTokens.motionCurve,
                        ),
                        child: child,
                      ),
                    ),
                  ),
              icon: const Icon(Icons.menu_book_outlined)),

          // S E A R C H    I C O N
          IconButton(
              key: searchIconKey,
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    filteredSurahs = pageIndex == 0
                        ? pageManager.favoritesNotifier.value
                        : surahs;
                  }
                });
              },
              // تسمية عربية لقارئ الشاشة (FR-24).
              tooltip: _isSearching
                  ? AppLocalizations.of(context).closeSearch
                  : AppLocalizations.of(context).searchSurah,
              icon: Icon(_isSearching ? Icons.close : Icons.search)),

          // L A Y O U T  S E T T I N G
          IconButton(
              key: changeViewKey,
              // تسمية عربية لقارئ الشاشة (FR-24).
              tooltip: AppLocalizations.of(context).toggleView,
              onPressed: () => setState(() => isListView = !isListView),
              icon: Icon(isListView ? Icons.list : Icons.grid_view)),
        ],
      );
}

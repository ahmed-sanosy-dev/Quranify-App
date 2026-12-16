// ignore_for_file: avoid_print, deprecated_member_use
// تدقيق FR-24: قياس آلي بأدوات Flutter نفسها (مناطق اللمس، تسميات قارئ الشاشة،
// تباين النص) على الشاشات الأساسية. يطبع الأرقام ولا يفشل البناء، ليكون قياسًا
// قبل/بعد.
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:quran_fi/l10n/app_localizations_ar.dart';
import 'package:quran_fi/main.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/notifications/notification_gateway_stub.dart';
import 'package:quran_fi/services/reminder_scheduler.dart';
import 'package:quran_fi/services/reminder_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/view_shape_provider.dart';
import 'package:quran_fi/themes/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/contrast.dart';
import 'helpers/fake_audio_handler.dart';

class _TestPageManager extends PageManager {
  @override
  void init() {}
}

Future<void> audit(WidgetTester tester, String screen) async {
  final guidelines = <String, AccessibilityGuideline>{
    'tap-target-48': androidTapTargetGuideline,
    'labeled': labeledTapTargetGuideline,
  };
  for (final entry in guidelines.entries) {
    try {
      await expectLater(tester, meetsGuideline(entry.value));
      print('AUDIT $screen ${entry.key} PASS');
    } catch (e) {
      final text = e.toString();
      final items = 'SemanticsNode#'.allMatches(text).length;
      print('AUDIT $screen ${entry.key} FAIL items=$items');
      print(text.split('\n').take(14).join('\n'));
    }
  }

  // التباين: مقاس من ستايل النص مش من البكسل.
  //
  // `textContrastGuideline` بتاع flutter_test بياخد لون النص من أكثر بكسل
  // متكرر جوه مستطيله. على نص عربي ١١px/٧٠٠ مفيش بكسل بيوصل للتغطية
  // الكاملة، فبيقرا ~٤٠٪ من اللون ويطلع نسبة غلط: رأس قسم «الثيم» على ليلة
  // المحراب ستايله `#9bb0aa` (٨٫٣٤:١) والفحص طلع ٢٫١٨. فحص بيفشل غلط
  // أخطر من مفيش فحص. التفاصيل في `test/helpers/contrast.dart`.
  final findings = measureContrast(
    tester,
    Theme.of(tester.element(find.byType(Scaffold).first))
        .scaffoldBackgroundColor,
  );
  final bad = findings.where((f) => !f.pass).toList();
  print(
      'AUDIT $screen contrast ${bad.isEmpty ? 'PASS' : 'FAIL items=${bad.length}'}');
  for (final f in bad.take(5)) {
    print('  $f');
  }
}

/// ترتيب التركيز: يمشي على شجرة الدلالات بترتيب التنقّل ويطبع إحداثيات كل هدف
/// لمس، ويتحقق إن الترتيب من فوق لتحت.
Future<void> auditTraversal(WidgetTester tester, String screen) async {
  final root = tester.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) {
    print('AUDIT $screen traversal NO-SEMANTICS');
    return;
  }
  final rects = <Rect>[];
  void walk(SemanticsNode n, Matrix4 parent) {
    final m = Matrix4.copy(parent);
    if (n.transform != null) m.multiply(n.transform!);
    if (n.getSemanticsData().hasAction(SemanticsAction.tap)) {
      rects.add(MatrixUtils.transformRect(m, n.rect));
    }
    for (final c
        in n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)) {
      walk(c, m);
    }
  }

  walk(root, Matrix4.identity());

  // محتوى الشاشة فوق شريط التبويبات: لازم يمشي من فوق لتحت. التداخل مسموح
  // لأن زر القلب جوه صف السورة.
  final content = rects.where((r) => r.top < 820).toList();
  var contentOk = true;
  for (var i = 1; i < content.length; i++) {
    final prev = content[i - 1];
    final cur = content[i];
    final overlaps = cur.top < prev.bottom && cur.bottom > prev.top;
    if (cur.top + 2 < prev.top && !overlaps) contentOk = false;
  }
  // شريط التبويبات في RTL: من اليمين للشمال.
  // شريط التبويبات هو آخر ثلاث عقد في ترتيب التنقّل.
  final nav = rects.length >= 3 ? rects.sublist(rects.length - 3) : <Rect>[];
  var navOk = true;
  for (var i = 1; i < nav.length; i++) {
    if (nav[i].left >= nav[i - 1].left) navOk = false;
  }
  print('AUDIT $screen traversal targets=${rects.length} '
      'contentTopToBottom=${contentOk ? 'PASS' : 'FAIL'} '
      'navRightToLeft=${nav.length < 2 ? 'n/a' : (navOk ? 'PASS' : 'FAIL')}');
  for (final r in rects.take(6)) {
    print('AUDIT $screen traversal rect=(${r.left.toStringAsFixed(0)},'
        '${r.top.toStringAsFixed(0)},${r.right.toStringAsFixed(0)},'
        '${r.bottom.toStringAsFixed(0)})');
  }
}

/// R5 (١٢ ديسمبر ٢٠٢٦): تسمية مكررة مرتين في نفس العقدة («مواقيت الصلاة،
/// مواقيت الصلاة») مش بيمسكها `labeledTapTargetGuideline`.
int auditNoDuplicateLabels(WidgetTester tester, String screen) {
  final root = tester.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) {
    print('AUDIT $screen duplicates NO-SEMANTICS');
    return 0;
  }
  var dup = 0;
  void walk(SemanticsNode n) {
    final label = n.getSemanticsData().label;
    if (label.isNotEmpty) {
      final parts = label.split('\n');
      if (parts.length > 1 && parts.toSet().length < parts.length) {
        dup++;
        print('AUDIT $screen duplicate "$label"');
      }
    }
    for (final c
        in n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)) {
      walk(c);
    }
  }

  walk(root);
  print('AUDIT $screen duplicates ${dup == 0 ? 'PASS' : 'FAIL items=$dup'}');
  return dup;
}

/// R5 (١٢ ديسمبر ٢٠٢٦): عيب متكرر — عقدتين بنفس الحدود بالحرف، واحدة ليبل
/// (مش قابلة للضغط) وواحدة تفاعلية. النتيجة: الاسم بيتقرا مرتين، والليبل
/// مش زرار. `labeledTapTargetGuideline` ما بيمسكش ده.
void auditDuplicateBounds(WidgetTester tester, String screen) {
  final root = tester.binding.pipelineOwner.semanticsOwner?.rootSemanticsNode;
  if (root == null) {
    print('AUDIT $screen bounds NO-SEMANTICS');
    return;
  }
  final byRect = <String, List<String>>{};
  void walk(SemanticsNode n, Matrix4 parent) {
    final m = Matrix4.copy(parent);
    if (n.transform != null) m.multiply(n.transform!);
    final data = n.getSemanticsData();
    if (data.label.isNotEmpty || data.hasAction(SemanticsAction.tap)) {
      final r = MatrixUtils.transformRect(m, n.rect);
      final key = '${r.left.round()},${r.top.round()},'
          '${r.right.round()},${r.bottom.round()}';
      byRect.putIfAbsent(key, () => <String>[]).add(
          '${data.hasAction(SemanticsAction.tap) ? 'TAP' : 'LBL'}:${data.label}');
    }
    for (final c
        in n.debugListChildrenInOrder(DebugSemanticsDumpOrder.traversalOrder)) {
      walk(c, m);
    }
  }

  walk(root, Matrix4.identity());
  var dups = 0;
  byRect.forEach((rect, items) {
    if (items.length > 1) {
      dups++;
      print('AUDIT $screen same-bounds [$rect] $items');
    }
  });
  print('AUDIT $screen same-bounds ${dups == 0 ? 'PASS' : 'FAIL items=$dups'}');
}

void main() {
  testWidgets('تدقيق الوصولية على الشاشات الأساسية', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'isFirstTime': false});
    if (getIt.isRegistered<AudioHandler>()) getIt.unregister<AudioHandler>();
    getIt.registerSingleton<AudioHandler>(FakeAudioHandler());
    if (getIt.isRegistered<PageManager>()) getIt.unregister<PageManager>();
    getIt.registerLazySingleton<PageManager>(() => _TestPageManager());
    if (getIt.isRegistered<ReminderSettings>()) {
      getIt.unregister<ReminderSettings>();
    }
    getIt.registerSingleton<ReminderSettings>(ReminderSettings());
    if (getIt.isRegistered<ReminderScheduler>()) {
      getIt.unregister<ReminderScheduler>();
    }
    getIt.registerSingleton<ReminderScheduler>(ReminderScheduler(
      settings: getIt<ReminderSettings>(),
      gateway: NoopNotificationGateway(),
    ));

    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => ViewShapeProvider()),
      ],
      child: const MyApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));

    final l10n = AppLocalizationsAr();
    await audit(tester, 'surahs');
    auditNoDuplicateLabels(tester, 'surahs');
    auditDuplicateBounds(tester, 'surahs');
    await auditTraversal(tester, 'surahs');

    // شاشة الإعدادات: النقر على نص التبويب لم ينقل الشاشة، فنجرّب أيقونة التبويب.
    // ١٥ ديسمبر ٢٠٢٦: أيقونة الإعدادات في الشريط العائم بقت شرائح (tune).
    await tester.tap(find.byIcon(Icons.settings).last);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    if (find.text(l10n.shareApp).evaluate().isEmpty) {
      print('AUDIT settings NOT-MEASURED');
    } else {
      await audit(tester, 'settings');
      // ١٦ ديسمبر ٢٠٢٦: صفوف الإعدادات بقت `SurfaceRow`، والـText جوّاها مش
      // مستثنى من الإتاحة زي ما كان في الصف القديم، فكل اسم كان بيتقرا مرتين.
      // ده بقى شرط مش لوج.
      expect(auditNoDuplicateLabels(tester, 'settings'), 0,
          reason: 'اسم الصف بيتقرا مرتين في الإعدادات');
      auditDuplicateBounds(tester, 'settings');
      await auditTraversal(tester, 'settings');
    }
  });
}

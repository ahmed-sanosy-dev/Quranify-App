// الودجت لازم يرسم بألوان الثيم المختار، وده يتثبت من الملفات اللي بتتبني.
//
// عيب (١٥ ديسمبر ٢٠٢٦، مقاس على المحاكي): الودجت طلع بخلفية #0C211B في الأربع
// ثيمات. الاختبار القديم كان بيدوّر على أربع سلاسل في الكوتلن وبينجح والودجت
// واقف على ثيم واحد. الاختبار الجديد بيسأل أسئلة تانية:
// ١) مين الودجتات المعلنة فعلًا في الـmanifest؟ (مش قايمة مكتوبة بالإيد)
// ٢) كل واحد فيهم بياخد لونه من مخزن الثيم وقت الرسم، ولا فيه طريق تاني للون؟
// ٣) أرقام المخزن مطابقة لأرقام Dart بالحرف؟
// ٤) حفظ الثيم وتحديث الودجت مسار واحد، ولا مسارين ممكن يفترقوا؟
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/themes/app_themes.dart';

const String kKotlinDir = 'android/app/src/main/kotlin/com/tarteel/app';

String _read(String path) {
  final file = File(path);
  expect(file.existsSync(), isTrue, reason: 'الملف مش موجود: $path');
  return file.readAsStringSync();
}

/// أسطر الكود من غير التعليقات (عشان الشرح ما يعدّيش كأنه كود).
List<String> _codeLines(String source) => source.split('\n').where((line) {
      final t = line.trim();
      return !t.startsWith('//') && !t.startsWith('*') && !t.startsWith('/*');
    }).toList();

/// أسماء مستقبلات الودجت المعلنة في الـmanifest.
List<String> _widgetProvidersFromManifest() {
  final manifest = _read('android/app/src/main/AndroidManifest.xml');
  final receivers = RegExp(r'<receiver[\s\S]*?</receiver>')
      .allMatches(manifest)
      .map((m) => m.group(0)!)
      .where((block) => block.contains('android.appwidget.provider'))
      .toList();
  expect(receivers, isNotEmpty, reason: 'مفيش أي ودجت معلن في الـmanifest');
  return receivers
      .map((block) =>
          RegExp(r'android:name="([^"]+)"').firstMatch(block)!.group(1)!)
      .map((name) => name.contains('.') ? name.split('.').last : name)
      .toList();
}

void main() {
  test('كل ودجت معلن في الـmanifest بياخد ألوانه من مخزن الثيم', () {
    final providers = _widgetProvidersFromManifest();
    // ودجتين في التطبيق: الآية والمواقيت.
    expect(providers, contains('TarteelWidgetProvider'));
    expect(providers, contains('TarteelPrayerWidgetProvider'));

    for (final provider in providers) {
      final source = _read('$kKotlinDir/$provider.kt');
      final code = _codeLines(source).join('\n');

      // لازم يمر على المخزن.
      expect(code.contains('WidgetTheme.current('), isTrue,
          reason: '$provider مش بيقرا الثيم من WidgetTheme وقت الرسم');

      // وممنوع أي لون مكتوب بإيده أو أي قراءة من prefs تانية.
      // لون هيكس معناه قناة ألفا كاملة (0xFF......). الأقنعة الحسابية زي
      // 0x00FFFFFF مش لون.
      expect(RegExp(r'0xFF[0-9A-Fa-f]{6}').hasMatch(code), isFalse,
          reason:
              '$provider فيه لون هيكس مكتوب — اللون لازم يجي من WidgetTheme');
      expect(code.contains('setBackgroundColor('), isFalse,
          reason: '$provider بيصبغ خلفية بلون مباشر بدل خلفية الثيم');
      // كل سطر بيرسم لون لازم ياخده من المخزن. (الـprefs الباقية في الملف
      // للنص: العنوان والآية والإسناد، مش للألوان.)
      for (final line in _codeLines(source)) {
        final paintsColour = line.contains('setTextColor(') ||
            line.contains('setBackgroundResource') ||
            line.contains('setInt(R.id.widget_root');
        if (paintsColour) {
          expect(line.contains('theme.'), isTrue,
              reason: '$provider بيرسم لون من غير المخزن: ${line.trim()}');
        }
      }
    }
  });

  test('مخزن الثيم بيقرا نفس المفتاح اللي التطبيق بيحفظ فيه', () {
    final store = _read('$kKotlinDir/WidgetTheme.kt');
    expect(store.contains('"FlutterSharedPreferences"'), isTrue);
    // المفتاح في Dart هو "themeId"، والـshared_preferences plugin بيحفظه
    // ببادئة flutter. — لو البادئة اتغيّرت، الاختبار ده بيفشل.
    final prefs = _read('lib/services/shared_prefs.dart');
    expect(prefs.contains('"themeId"'), isTrue,
        reason: 'Dart بيحفظ الثيم بمفتاح themeId');
    expect(store.contains('"flutter.themeId"'), isTrue,
        reason: 'الـnative لازم يقرا flutter.themeId (نفس المفتاح بالبادئة)');
  });

  test('ألوان المخزن = ألوان Dart بالحرف لكل ثيم', () {
    final store = _read('$kKotlinDir/WidgetTheme.kt');
    for (final theme in kTarteelThemeSet) {
      // المعرّف موجود كفرع في when.
      expect(store.contains('"${theme.id}"'), isTrue,
          reason: 'المعرّف ${theme.id} مش في WidgetTheme');

      String hex(int argb) =>
          '0xFF${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
      for (final value in <int>[
        theme.palette.surface.toARGB32(),
        theme.palette.text.toARGB32(),
        theme.palette.secondaryText.toARGB32(),
        theme.palette.accent.toARGB32(),
      ]) {
        expect(store.contains(hex(value)), isTrue,
            reason: '${theme.id}: اللون ${hex(value)} مش موجود في WidgetTheme');
      }
    }
  });

  test('حفظ الثيم وتحديث الودجت مسار واحد', () {
    // Dart: الحفظ وبعدها refreshWidgets في نفس الدالة.
    final provider = _read('lib/themes/theme_provider.dart');
    expect(provider.contains('setThemeId('), isTrue);
    expect(provider.contains('refreshWidgets()'), isTrue,
        reason: 'تغيير الثيم لازم يطلب إعادة رسم الودجت');
    final saveIndex =
        provider.indexOf('Future<void> _persistAndRefreshWidgets');
    expect(saveIndex, greaterThan(-1));
    final body = provider.substring(saveIndex);
    expect(
        body.indexOf('setThemeId('), lessThan(body.indexOf('refreshWidgets()')),
        reason: 'لازم نحفظ المعرّف قبل ما نطلب إعادة الرسم');

    // Native: النداء بيحدّث كل الودجتات المعلنة، مش ودجت واحد بالاسم.
    final activity = _read('$kKotlinDir/MainActivity.kt');
    expect(activity.contains('"refreshWidgets"'), isTrue);
    expect(activity.contains('TarteelWidgets.refreshAll(this)'), isTrue);
    final store = _read('$kKotlinDir/WidgetTheme.kt');
    expect(store.contains('getPackageInfo'), isTrue,
        reason: 'قايمة الودجتات لازم تتعّدد من الـmanifest مش من ثابت');
    expect(store.contains('android.appwidget.provider'), isTrue);
  });

  test('الودجت مبقاش فيه prefs تانية للألوان', () {
    final provider = _read('$kKotlinDir/TarteelWidgetProvider.kt');
    for (final key in <String>[
      'KEY_THEME_ID',
      'KEY_COLOR_SURFACE',
      'KEY_COLOR_TEXT',
      'KEY_COLOR_ACCENT',
    ]) {
      expect(provider.contains(key), isFalse,
          reason: '$key لسه موجود — دي نسخة تانية من الاختيار');
    }
  });

  test('الآية في وسط المساحة بين العنوان والإسناد (مش ملزوقة فوق)', () {
    // عيب (١٥ ديسمبر ٢٠٢٦، مراجعة المحاكي): الكارت كان بيبان ناقص لأن الآية
    // بتقعد تحت العنوان مباشرة وتسيب نص المساحة فاضية. الحل: الجسم بياخد
    // المساحة كلها (weight=1) والنص بيتوسّط فيها رأسيًا.
    final layout = _read('android/app/src/main/res/layout/tarteel_widget.xml');
    final body = RegExp(r'<TextView[^>]*widget_body[\s\S]*?/>')
        .firstMatch(layout)!
        .group(0)!;
    expect(body.contains('android:layout_weight="1"'), isTrue,
        reason: 'جسم الآية لازم ياخد المساحة الباقية');
    expect(body.contains('center_vertical'), isTrue,
        reason: 'النص لازم يتوسّط رأسيًا في المساحة');
  });

  test('كل ودجت عنده info xml وتخطيط موجودين', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');
    final infos = RegExp(r'android:resource="@xml/([a-z_]+)"')
        .allMatches(manifest)
        .map((m) => m.group(1)!)
        .where((name) => name.contains('widget'))
        .toList();
    expect(
        infos.toSet(),
        containsAll(<String>[
          'tarteel_widget_info',
          'tarteel_prayer_widget_info',
        ]));
    for (final info in infos.toSet()) {
      expect(
          File('android/app/src/main/res/xml/$info.xml').existsSync(), isTrue,
          reason: 'info ناقص: $info');
    }
    for (final layout in <String>[
      'tarteel_widget',
      'tarteel_prayer_widget',
    ]) {
      expect(File('android/app/src/main/res/layout/$layout.xml').existsSync(),
          isTrue,
          reason: 'تخطيط ناقص: $layout');
    }
  });

  test('عدّاد الودجت ما بيعرضش رقم قديم: وقت بدل عدّاد لما البيانات تقدم', () {
    // عيب محتمل: Chronometer بيفضل يعد على أساس قديم لو مفيش إعادة رسم.
    // القاعدة في الكود: البيانات مش بتاعة النهارده أو وقت الصلاة عدّى ⇒
    // العدّاد بيتخفي وبيتعرض وقت الصلاة.
    final prayer = _read('$kKotlinDir/TarteelPrayerWidgetProvider.kt');
    expect(prayer.contains('dayKey(Calendar.getInstance())'), isTrue);
    expect(prayer.contains('nextAt > now'), isTrue,
        reason: 'لازم يتأكد إن وقت الصلاة الجاية لسه جاي');
    expect(
        prayer.contains(
            'setViewVisibility(R.id.prayer_widget_countdown, View.GONE)'),
        isTrue,
        reason: 'العدّاد لازم يتخفي بدل ما يعرض رقم قديم');
    // وبيتعرض الوقت الصحيح في الحالتين: النص الجاهز ١٢ ساعة بـص/م اللي
    // التطبيق كتبه، ولو مش موجود بيحسبه الـnative بنفس الصيغة.
    expect(prayer.contains('label(prefs, nextAt, prefix = prefix)'), isTrue);
    expect(prayer.contains('return clock(epochMs)'), isTrue,
        reason: 'صيغة احتياطية لو الـprefs القديمة ملهاش نص جاهز');
  });
}

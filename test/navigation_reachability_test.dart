// كل شاشة مكتوبة في `lib/` لازم يكون فيه مسار تنقل حقيقي بيوصلها.
//
// **قرار الأب (٢٤ ديسمبر ٢٠٢٦):** «سطح موجود ومش مربوط ميتحسبش موجود». السبب:
// `MushafSurahPage` كانت مكتوبة وكاملة وبتشتغل في الاختبارات، **ومفيش زرار
// واحد في التطبيق بيوصلها** — وكل صور سطح القراءة اللي اتعملت عليها (بطاقة
// خيارات الآية، قائمة التكرار، الترجمة تحت الآية) كانت صور سطح مش موجود
// للمستخدم. الاختبار ده بيمنع تكرار الغلطة.
//
// الطريقة: بنقرا كل ملفات `lib/`، وبنبني رسم تنقل: ملف بيشير لكلاس معرّف في
// ملف تاني = حرف. البداية `lib/main.dart` (نقطة دخول التطبيق)، والوصول
// انتقالي. أي شاشة (`StatefulWidget`/`StatelessWidget`) مش متوصَّلة = فشل.
//
// التعليقات بتتشال قبل البحث، عشان ذكر كلاس في تعليق ما يبقاش «مسار».
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// شاشات لسه مش مربوطة — **دين مسجّل، مش إذن**.
///
/// التست بيفشل في الحالتين: لو شاشة جديدة ظهرت مش مربوطة، ولو واحدة من دول
/// اتصلحت (عشان تتشال من القايمة ومتبقاش دين مخفي).
const Map<String, String> kKnownOrphans = <String, String>{
  // دي **نسخ قديمة** من شاشات موجودة، مش شاشات ناقصة: الإعدادات › المحتوى
  // بتفتح `TasbihScreenB` و`RadioScreenB` و`VideosScreenB` و`HadithScreenB`
  // و`AsmaAllahScreenB`، و«عن التطبيق» بتفتح `AboutScreenB`. القديمة دي
  // مكتوبة ومش متوصّلة بأي مسار — دين مسجّل، وقرار مسحها للأب.
  'TasbihPage': 'نسخة قديمة؛ المستخدم بيشوف TasbihScreenB من الإعدادات',
  'RadioPage': 'نسخة قديمة؛ المستخدم بيشوف RadioScreenB من الإعدادات',
  'VideosPage': 'نسخة قديمة؛ المستخدم بيشوف VideosScreenB من الإعدادات',
  'TilawaVideoPage': 'مشغّل تابع لنسخة الفيديوهات القديمة',
  'HadithPage': 'نسخة قديمة؛ المستخدم بيشوف HadithScreenB من الإعدادات',
  'HadithDetailPage': 'تفاصيل تابعة لنسخة الحديث القديمة',
  'AsmaAllahPage': 'نسخة قديمة؛ المستخدم بيشوف AsmaAllahScreenB من الإعدادات',
  'AsmaDetailPage': 'تفاصيل تابعة لنسخة أسماء الله القديمة',
  'AboutPage': 'نسخة قديمة؛ المستخدم بيشوف AboutScreenB من الإعدادات',
};

class _Lib {
  _Lib() {
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final raw = entity.readAsStringSync();
      _sources[entity.path] = _stripComments(raw);
    }
    for (final entry in _sources.entries) {
      for (final match in RegExp(
              r'class\s+(\w+)\s+extends\s+(?:StatefulWidget|StatelessWidget)\b')
          .allMatches(entry.value)) {
        _owner.putIfAbsent(match.group(1)!, () => entry.key);
      }
    }
    for (final entry in _sources.entries) {
      final tokens = RegExp(r'\b[A-Z]\w+\b')
          .allMatches(entry.value)
          .map((m) => m.group(0)!)
          .toSet();
      for (final token in tokens) {
        final owner = _owner[token];
        if (owner != null && owner != entry.key) {
          _edges.putIfAbsent(entry.key, () => <String>{}).add(owner);
        }
      }
    }
  }

  final Map<String, String> _sources = <String, String>{};
  final Map<String, String> _owner = <String, String>{};
  final Map<String, Set<String>> _edges = <String, Set<String>>{};

  static String _stripComments(String source) => source
      .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '')
      .replaceAll(RegExp(r'//[^\n]*'), '');

  Set<String> reachableFrom(String entry) {
    final seen = <String>{entry};
    final queue = <String>[entry];
    while (queue.isNotEmpty) {
      final file = queue.removeLast();
      for (final next in _edges[file] ?? const <String>{}) {
        if (seen.add(next)) queue.add(next);
      }
    }
    return seen;
  }

  /// الشاشات = كلاسات الواجهة العامة المعرّفة في `lib/pages/`. الملفات
  /// المساعدة (components) مش شاشات، والكلاسات اللي بتبدأ بـ`_` خاصة.
  List<String> orphans(Set<String> reachable) => <String>[
        for (final entry in _owner.entries)
          if (!reachable.contains(entry.value) &&
              entry.value.startsWith('lib/pages/') &&
              entry.key.startsWith(RegExp(r'[A-Z]')))
            entry.key,
      ]..sort();
}

void main() {
  test('كل شاشة في lib لها مسار تنقل من main.dart', () {
    final lib = _Lib();
    final reachable = lib.reachableFrom('lib/main.dart');
    final orphans = lib.orphans(reachable);
    // ignore: avoid_print
    print('reachable_files=${reachable.length} '
        'orphans=${orphans.join(",")}');
    expect(reachable.length, greaterThan(20),
        reason: 'الرسم اتبنى غلط — مسارات قليلة أوي');

    final unexpected = orphans
        .where((name) => !kKnownOrphans.containsKey(name))
        .toList();
    expect(unexpected, isEmpty,
        reason: 'شاشات مكتوبة ومش مربوطة بأي مسار: ${unexpected.join(", ")}. '
            'اربطها أو ضيفها لـkKnownOrphans بسبب مكتوب.');

    final fixed =
        kKnownOrphans.keys.where((name) => !orphans.contains(name)).toList();
    expect(fixed, isEmpty,
        reason: 'الشاشات دي بقت مربوطة: ${fixed.join(", ")} — شيلها من '
            'kKnownOrphans عشان القايمة تفضل حقيقة.');
  });

  test('عرض نص السورة مربوط من صفحة المصحف (بند ٤)', () {
    final pages = File('lib/pages/mushaf_pages_page.dart').readAsStringSync();
    expect(pages.contains('MushafSurahPage('), isTrue,
        reason: 'مفيش مسار لعرض نص السورة من صفحة المصحف');
    expect(pages.contains('عرض نص السورة'), isTrue,
        reason: 'الزرار لازم يكون له اسم مفهوم في التلميح');
    final surah = File('lib/pages/mushaf_surah_page.dart').readAsStringSync();
    expect(surah.contains('عرض الصفحات'), isTrue,
        reason: 'مفيش رجوع لعرض الصفحات من شاشة النص');
  });
}

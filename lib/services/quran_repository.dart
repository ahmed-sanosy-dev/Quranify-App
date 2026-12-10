import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// سورة في فهرس المصحف: اسمها ورقمها وعدد آياتها ونوع نزولها.
class QuranSurah {
  const QuranSurah({
    required this.index,
    required this.name,
    required this.transliteration,
    required this.englishName,
    required this.ayahCount,
    required this.revelationType,
    required this.basmala,
  });

  /// رقم السورة من ١ إلى ١١٤.
  final int index;

  /// الاسم العربي كما في فهرس تنزيل.
  final String name;

  /// الاسم بالنقل اللاتيني.
  final String transliteration;

  /// الاسم بالإنجليزية.
  final String englishName;

  /// عدد الآيات.
  final int ayahCount;

  /// Meccan أو Medinan.
  final String revelationType;

  /// بسملة مطلع السورة كما وردت في الأصل لهذه السورة، أو null إن لم تُفتتح بها.
  ///
  /// النص مأخوذ من أول آية في ملف تنزيل نفسه، لا مكتوبًا بيد، لأن رسمه يختلف
  /// بين سورة وأخرى في الأصل (سورتا التين والقدر فيهما شدّة على الباء).
  final String? basmala;

  /// هل تُفتتح السورة بالبسملة كسطر مستقل قبل أول آية.
  bool get hasBasmala => basmala != null;
}

/// آية واحدة: النص العثماني للعرض، والنص النظيف للبحث.
class QuranVerse {
  const QuranVerse({
    required this.surah,
    required this.ayah,
    required this.uthmani,
    required this.simple,
  });

  final int surah;
  final int ayah;

  /// النص العثماني كما في مصحف تنزيل، بلا البسملة المفتتحة للسورة.
  final String uthmani;

  /// النص النظيف بلا تشكيل، للبحث فقط ولا يُعرض للقراءة.
  final String simple;

  /// مفتاح ثابت للآية، مثل `2:255`.
  String get key => '$surah:$ayah';
}

/// مصحف محمّل في الذاكرة.
class QuranMushaf {
  QuranMushaf({required this.surahs, required List<QuranVerse> verses})
      : _verses = verses,
        _bySurah = <int, List<QuranVerse>>{} {
    for (final verse in verses) {
      _bySurah.putIfAbsent(verse.surah, () => <QuranVerse>[]).add(verse);
    }
  }

  final List<QuranSurah> surahs;
  final List<QuranVerse> _verses;
  final Map<int, List<QuranVerse>> _bySurah;

  int get verseCount => _verses.length;

  List<QuranVerse> get verses => List<QuranVerse>.unmodifiable(_verses);

  QuranSurah? surah(int index) {
    if (index < 1 || index > surahs.length) return null;
    return surahs[index - 1];
  }

  List<QuranVerse> versesOf(int surahIndex) =>
      List<QuranVerse>.unmodifiable(_bySurah[surahIndex] ?? const <QuranVerse>[]);

  QuranVerse? verse(int surahIndex, int ayah) {
    final list = _bySurah[surahIndex];
    if (list == null || ayah < 1 || ayah > list.length) return null;
    return list[ayah - 1];
  }
}

/// يقرأ نص المصحف من أصول منسوخة حرفيًا من تنزيل، بلا أي تعديل على الحروف.
///
/// المصدر: tanzil.net، نص عثماني ونص نظيف (simple-clean) وفهرس السور
/// (quran-data.xml)، ترخيص CC BY 3.0. الملفات منسوخة كما نُزّلت في
/// `assets/quran/`، والبصمات في `docs/asset-register.md`.
///
/// البسملة: ملف تنزيل يضع بسملة مطلع السورة ملتصقة بأول آية. تُفصل هنا في
/// القراءة فقط (لا في الأصل) وتُعرض كسطر مستقل، وهو التقسيم المتبع في المصاحف.
/// إعادة الوصل تعطي نص تنزيل بالحرف، وهذا مفحوص في الاختبارات.
class QuranRepository {
  const QuranRepository({
    AssetBundle? bundle,
    this.uthmaniAsset = defaultUthmaniAsset,
    this.simpleAsset = defaultSimpleAsset,
    this.metadataAsset = defaultMetadataAsset,
  }) : _bundle = bundle;

  static const String defaultUthmaniAsset = 'assets/quran/quran-uthmani.txt';
  static const String defaultSimpleAsset = 'assets/quran/quran-simple-clean.txt';
  static const String defaultMetadataAsset =
      'assets/quran/surah-metadata.json';

  static const String sourceUrl = 'https://tanzil.net/download/';

  /// كلمات البسملة في النص النظيف، وتُستعمل للتعرف على مطلعها في النصين.
  static const List<String> basmalaWords = <String>[
    'بسم',
    'الله',
    'الرحمن',
    'الرحيم',
  ];

  /// السور التي لا تُفتتح ببسملة قبل أول آية: الفاتحة (بسملتها آية) والتوبة.
  static const Set<int> surahsWithoutBasmala = <int>{1, 9};

  final AssetBundle? _bundle;
  final String uthmaniAsset;
  final String simpleAsset;
  final String metadataAsset;

  /// تحميل المصحف كاملًا.
  ///
  /// عيب ٣ (١٠ ديسمبر ٢٠٢٦): قراءة الملفات وتحليل الـJSON كانا على الـmain
  /// isolate، فالتطبيق كان بيتجمّد لحظيًا عند أول تحميل. القراءة (I/O) تفضل
  /// غير متزامنة، والتحليل التقيل يروح على isolate منفصل عبر `compute`.
  Future<QuranMushaf> load() async {
    final bundle = _bundle ?? rootBundle;
    final uthmaniRaw = await bundle.loadString(uthmaniAsset);
    final simpleRaw = await bundle.loadString(simpleAsset);
    final metadataRaw = await bundle.loadString(metadataAsset);

    return compute(_buildMushafFromRaw, <String>[
      uthmaniRaw,
      simpleRaw,
      metadataRaw,
    ]);
  }

  static List<_RawVerse> _parseVerses(String raw) {
    final result = <_RawVerse>[];
    for (final line in const LineSplitter().convert(raw)) {
      if (line.isEmpty || line.startsWith('#')) continue;
      final first = line.indexOf('|');
      final second = line.indexOf('|', first + 1);
      if (first <= 0 || second <= first) {
        throw FormatException('سطر غير متوقع في نص المصحف', line);
      }
      result.add(
        _RawVerse(
          surah: int.parse(line.substring(0, first)),
          ayah: int.parse(line.substring(first + 1, second)),
          text: line.substring(second + 1),
        ),
      );
    }
    return result;
  }

  /// يفصل بسملة مطلع السورة عن أول آية في النصين.
  ///
  /// التعرف عليها بالكلمات في النص النظيف (بلا تشكيل) لأن رسم النص العثماني
  /// يختلف بين السور. القطع من النص العثماني بعدد الكلمات نفسه، فيبقى النص
  /// الباقي حرفيًا كما في الأصل، وإعادة الوصل تعطيه بالحرف.
  static _SplitVerse? _splitBasmala(String uthmani, String simple) {
    final simpleWords = simple.split(' ');
    if (simpleWords.length <= basmalaWords.length) return null;
    for (var i = 0; i < basmalaWords.length; i++) {
      if (simpleWords[i] != basmalaWords[i]) return null;
    }
    final uthmaniWords = uthmani.split(' ');
    if (uthmaniWords.length <= basmalaWords.length) return null;
    return _SplitVerse(
      basmala: uthmaniWords.take(basmalaWords.length).join(' '),
      restUthmani: uthmaniWords.skip(basmalaWords.length).join(' '),
      restSimple: simpleWords.skip(basmalaWords.length).join(' '),
    );
  }
}

class _RawVerse {
  const _RawVerse({
    required this.surah,
    required this.ayah,
    required this.text,
  });

  final int surah;
  final int ayah;
  final String text;
}

class _SplitVerse {
  const _SplitVerse({
    required this.basmala,
    required this.restUthmani,
    required this.restSimple,
  });

  final String basmala;
  final String restUthmani;
  final String restSimple;
}


/// تحليل نصوص المصحف — يعمل على isolate منفصل (أو inline على الويب).
QuranMushaf _buildMushafFromRaw(List<String> raws) {
  final uthmaniRaw = raws[0];
  final simpleRaw = raws[1];
  final metadataRaw = raws[2];
    final uthmani = QuranRepository._parseVerses(uthmaniRaw);
    final simple = QuranRepository._parseVerses(simpleRaw);
    if (uthmani.length != simple.length) {
      throw StateError('عدد آيات النصين مختلف: ${uthmani.length} و${simple.length}');
    }

    final metadata = (jsonDecode(metadataRaw) as Map<String, dynamic>)['surahs']
        as List<dynamic>;

    // بسملة كل سورة تُقتطع من أول آية في النصين معًا، وتُحفظ كما هي.
    final basmalaOf = <int, String>{};
    final strippedUthmani = <String>[];
    final strippedSimple = <String>[];
    for (var i = 0; i < uthmani.length; i++) {
      final a = uthmani[i];
      final b = simple[i];
      final opening = a.ayah == 1 && !QuranRepository.surahsWithoutBasmala.contains(a.surah);
      final split = opening ? QuranRepository._splitBasmala(a.text, b.text) : null;
      if (opening && split == null) {
        throw StateError('السورة ${a.surah} لا تبدأ بالبسملة في الأصل');
      }
      if (split != null) basmalaOf[a.surah] = split.basmala;
      strippedUthmani.add(split?.restUthmani ?? a.text);
      strippedSimple.add(split?.restSimple ?? b.text);
    }

    final surahs = <QuranSurah>[];
    for (final entry in metadata) {
      final map = entry as Map<String, dynamic>;
      final index = map['index'] as int;
      surahs.add(
        QuranSurah(
          index: index,
          name: map['name'] as String,
          transliteration: map['tname'] as String,
          englishName: map['ename'] as String,
          ayahCount: map['ayas'] as int,
          revelationType: map['type'] as String,
          basmala: basmalaOf[index],
        ),
      );
    }

    final verses = <QuranVerse>[];
    for (var i = 0; i < uthmani.length; i++) {
      final a = uthmani[i];
      final b = simple[i];
      if (a.surah != b.surah || a.ayah != b.ayah) {
        throw StateError('ترتيب النصين مختلف عند ${a.surah}:${a.ayah}');
      }
      verses.add(
        QuranVerse(
          surah: a.surah,
          ayah: a.ayah,
          uthmani: strippedUthmani[i],
          simple: strippedSimple[i],
        ),
      );
    }

    for (final surah in surahs) {
      final count = verses.where((v) => v.surah == surah.index).length;
      if (count != surah.ayahCount) {
        throw StateError(
          'عدد آيات السورة ${surah.index} لا يطابق الفهرس: $count ≠ ${surah.ayahCount}',
        );
      }
    }

    return QuranMushaf(surahs: surahs, verses: verses);
}

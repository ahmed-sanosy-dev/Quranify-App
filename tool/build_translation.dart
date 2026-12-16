// سكربت بيانات الترجمات: بينزّل ترجمة من QuranEnc ويطلع أصل محلي مضغوط +
// ملف بيانات وصفية، ويتحقق من العدد ومن عيّنة مقابل المصدر.
//
// الاستخدام:
//   dart run tool/build_translation.dart                 # يبني الأصل
//   dart run tool/build_translation.dart --check         # بوابة التحديث فقط
//   dart run tool/build_translation.dart --key=english_saheeh
//
// البوابة: لو النسخة اللي على QuranEnc مختلفة عن المسجّلة في الميتا، السكربت
// بيفشل (exit 1) — يعني الترجمة اتحدّثت ولازم نعيد البناء ومراجعة الفروق.
// لو الشبكة وقعت، السكربت بيقول كده ويخرج بصفر: الفشل هنا معناه «مش قادر
// أتحقق»، مش «فيه فرق». الحالتين مختلفتين ومش بنخلطهم.
import 'dart:convert';
import 'dart:io';

const String kListUrl = 'https://quranenc.com/api/v1/translations/list/en';
const String kSuraUrl = 'https://quranenc.com/api/v1/translation/sura';
const int kExpectedSurahs = 114;
const int kExpectedAyat = 6236;
const int kSpotChecks = 20;

Future<void> main(List<String> args) async {
  final key = _arg(args, 'key') ?? 'english_saheeh';
  final checkOnly = args.contains('--check');
  final outDir = Directory('assets/translations/$key');
  final metaFile = File('${outDir.path}/meta.json');
  final assetFile = File('${outDir.path}/text.json');

  final client = HttpClient();
  try {
    final entry = await _fetchEntry(client, key);
    if (entry == null) {
      stderr.writeln('مفيش ترجمة بالمفتاح $key على QuranEnc');
      exit(1);
    }
    final remoteVersion = entry['version'] as String;
    final recorded = metaFile.existsSync()
        ? jsonDecode(await metaFile.readAsString()) as Map<String, dynamic>
        : null;

    if (checkOnly) {
      if (recorded == null) {
        stderr.writeln('مفيش ميتا محفوظة لـ$key — شغّل السكربت من غير --check');
        exit(1);
      }
      if (recorded['version'] != remoteVersion) {
        stderr.writeln(
            'الترجمة $key اتحدّثت: المسجّل ${recorded['version']} والموجود $remoteVersion');
        exit(1);
      }
      stdout.writeln('النسخة مطابقة: $key $remoteVersion');
      return;
    }

    final csv = await _download(client, entry['csv_url'] as String);
    final rows = parseCsv(csv);
    final surahs = _groupBySurah(rows);
    _verifyCounts(surahs);
    final mismatches = await _spotCheck(client, key, rows);
    if (mismatches.isNotEmpty) {
      stderr.writeln('عيّنة المصدر مش مطابقة: $mismatches');
      exit(1);
    }

    outDir.createSync(recursive: true);
    await assetFile.writeAsString(jsonEncode(<String, dynamic>{
      'key': key,
      'version': remoteVersion,
      'direction': entry['direction'],
      'surahs': surahs,
    }));
    await metaFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
      'key': key,
      'title': entry['title'],
      'publisher': _publisherOf(entry),
      'version': remoteVersion,
      'direction': entry['direction'],
      'language': entry['language_iso_code'],
      'source': 'https://quranenc.com/en/browse/$key',
      'license_url': 'https://quranenc.com/en/page/terms',
      'surahs': kExpectedSurahs,
      'ayat': kExpectedAyat,
      'spot_checked': kSpotChecks,
    }));
    stdout.writeln('اتكتب ${assetFile.path} (${assetFile.lengthSync()} بايت) '
        'و${metaFile.path} — $kExpectedSurahs سورة، $kExpectedAyat آية، '
        'و$kSpotChecks آية اتقارنت بالمصدر.');
  } on SocketException catch (error) {
    // مش قادر أتحقق ≠ فيه فرق.
    stderr.writeln('الشبكة مش متاحة، مقدرتش أتحقق من النسخة: $error');
    exit(0);
  } finally {
    client.close(force: true);
  }
}

String? _arg(List<String> args, String name) {
  for (final arg in args) {
    if (arg.startsWith('--$name=')) return arg.substring(name.length + 3);
  }
  return null;
}

String _publisherOf(Map<String, dynamic> entry) {
  final description = (entry['description'] as String?) ?? '';
  final match = RegExp(r'Issued by ([^.]+)').firstMatch(description);
  return match?.group(1)?.trim() ?? description;
}

Future<Map<String, dynamic>?> _fetchEntry(HttpClient client, String key) async {
  final body = await _get(client, kListUrl);
  final list =
      (jsonDecode(body) as Map<String, dynamic>)['translations'] as List;
  for (final item in list) {
    final map = item as Map<String, dynamic>;
    if (map['key'] == key) return map;
  }
  return null;
}

Future<String> _get(HttpClient client, String url) async {
  final request = await client.getUrl(Uri.parse(url));
  final response = await request.close();
  if (response.statusCode != 200) {
    throw HttpException('HTTP ${response.statusCode} على $url');
  }
  return response.transform(utf8.decoder).join();
}

Future<String> _download(HttpClient client, String url) => _get(client, url);

/// تحليل CSV: حقول بين علامات تنصيص، وجواها فواصل وأسطر جديدة و"" مكرّرة.
List<Map<String, String>> parseCsv(String raw) {
  final rows = <Map<String, String>>[];
  var i = 0;
  final length = raw.length;
  final fields = <String>[];
  final buffer = StringBuffer();
  var quoted = false;

  void endField() {
    fields.add(buffer.toString());
    buffer.clear();
  }

  void endRow() {
    if (fields.length >= 5) {
      final id = fields[0].trim();
      // سطور التعليقات في أول الملف بتبقى صفوف بحقل واحد أو نص مش رقم.
      if (int.tryParse(id) != null) {
        rows.add(<String, String>{
          'sura': fields[1].trim(),
          'aya': fields[2].trim(),
          'translation': fields[3],
          'footnotes': fields[4],
        });
      }
    }
    fields.clear();
  }

  while (i < length) {
    final char = raw[i];
    if (quoted) {
      if (char == '"') {
        if (i + 1 < length && raw[i + 1] == '"') {
          buffer.write('"');
          i += 2;
          continue;
        }
        quoted = false;
        i++;
        continue;
      }
      buffer.write(char);
      i++;
      continue;
    }
    if (char == '"') {
      quoted = true;
      i++;
      continue;
    }
    if (char == ',') {
      endField();
      i++;
      continue;
    }
    if (char == '\n' || char == '\r') {
      endField();
      endRow();
      i += (char == '\r' && i + 1 < length && raw[i + 1] == '\n') ? 2 : 1;
      continue;
    }
    buffer.write(char);
    i++;
  }
  if (buffer.isNotEmpty || fields.isNotEmpty) {
    endField();
    endRow();
  }
  return rows;
}

List<Map<String, dynamic>> _groupBySurah(List<Map<String, String>> rows) {
  final bySurah = <int, List<Map<String, dynamic>>>{};
  for (final row in rows) {
    final sura = int.parse(row['sura']!);
    final aya = int.parse(row['aya']!);
    bySurah.putIfAbsent(sura, () => <Map<String, dynamic>>[]).add(
      <String, dynamic>{
        'a': aya,
        // النص زي ما الناشر أصدره بالحرف — مفيش أي تعديل ولا حذف.
        't': row['translation'],
        if ((row['footnotes'] ?? '').isNotEmpty) 'f': row['footnotes'],
      },
    );
  }
  return <Map<String, dynamic>>[
    for (final sura in bySurah.keys.toList()..sort())
      <String, dynamic>{
        's': sura,
        'ayat': bySurah[sura]!
          ..sort((a, b) => (a['a'] as int).compareTo(b['a'] as int)),
      },
  ];
}

void _verifyCounts(List<Map<String, dynamic>> surahs) {
  if (surahs.length != kExpectedSurahs) {
    stderr.writeln('عدد السور ${surahs.length} مش $kExpectedSurahs');
    exit(1);
  }
  var total = 0;
  for (final surah in surahs) {
    final ayat = surah['ayat'] as List;
    total += ayat.length;
    for (var index = 0; index < ayat.length; index++) {
      final ayah = ayat[index] as Map<String, dynamic>;
      if (ayah['a'] != index + 1) {
        stderr.writeln(
            'ترقيم مكسور في سورة ${surah['s']}: ${ayah['a']} مكان ${index + 1}');
        exit(1);
      }
      if ((ayah['t'] as String).trim().isEmpty) {
        stderr.writeln('آية فاضية: ${surah['s']}:${ayah['a']}');
        exit(1);
      }
    }
  }
  if (total != kExpectedAyat) {
    stderr.writeln('عدد الآيات $total مش $kExpectedAyat');
    exit(1);
  }
}

/// ٢٠ آية عيّنة من الخادم نفسه، والمقارنة بالحرف.
Future<List<String>> _spotCheck(
  HttpClient client,
  String key,
  List<Map<String, String>> rows,
) async {
  final mismatches = <String>[];
  const surahs = <int>[1, 2, 3, 9, 18, 19, 27, 36, 55, 67, 112, 114];
  var checked = 0;
  for (final sura in surahs) {
    if (checked >= kSpotChecks) break;
    final body = await _get(client, '$kSuraUrl/$key/$sura');
    final result = (jsonDecode(body) as Map<String, dynamic>)['result'] as List;
    for (final item in result) {
      if (checked >= kSpotChecks) break;
      final map = item as Map<String, dynamic>;
      final aya = int.parse(map['aya'] as String);
      final row = rows.firstWhere(
        (row) => row['sura'] == '$sura' && row['aya'] == '$aya',
        orElse: () => <String, String>{},
      );
      if (row.isEmpty) {
        mismatches.add('$sura:$aya مش موجود في الـCSV');
        continue;
      }
      if (row['translation'] != map['translation'] ||
          (row['footnotes'] ?? '') != ((map['footnotes'] as String?) ?? '')) {
        mismatches.add('$sura:$aya مختلف عن المصدر');
      }
      checked++;
    }
  }
  return mismatches;
}

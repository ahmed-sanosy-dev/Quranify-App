// حارس قاعدة الأرقام العربية-الهندية في طبقة اللغة.
//
// ١٦ ديسمبر ٢٠٢٦: السطح العربي كان بيطلع «الدورات: 0» و«5 سور في القائمة»
// لأن الـplaceholder كان `type: int` والرقم بيتحط خام في النص. القاعدة في
// السبيك مش بتنفذ لوحدها — الحارس هنا بيفشل البناء على أي رقم بيتحط خام.
//
// القاعدة: أي placeholder رقمي (int/num/double) في نص عربي لازم يكون
// `count` بتاع صيغة الجمع فقط، ولازم يكون معاه placeholder نصي بيشيل الأرقام
// المنسّقة (`n`). يعني الرقم بيوصل للنص منسّق، مش خام.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';

const Set<String> _numericTypes = <String>{'int', 'num', 'double'};

/// الحقول الرقمية المسموحة: `count` للجمع، وبيشيل الأرقام placeholder نصي.
const Set<String> _allowedNumericNames = <String>{'count'};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('مفيش رقم خام في نصوص app_ar.arb', () {
    final arb = jsonDecode(File('lib/l10n/app_ar.arb').readAsStringSync())
        as Map<String, dynamic>;
    final violations = <String>[];
    final table = <String>[];

    for (final entry in arb.entries) {
      final key = entry.key;
      if (key.startsWith('@') || entry.value is! String) continue;
      final meta = arb['@$key'];
      if (meta is! Map) continue;
      final placeholders = meta['placeholders'];
      if (placeholders is! Map) continue;

      final types = <String, String>{};
      for (final ph in placeholders.entries) {
        final spec = ph.value;
        final type =
            spec is Map ? (spec['type'] as String? ?? 'String') : 'String';
        types[ph.key as String] = type;
      }
      final numeric = types.entries
          .where((e) => _numericTypes.contains(e.value))
          .map((e) => e.key)
          .toList();
      final hasStringSibling = types.values.any((t) => t == 'String');
      table.add('$key → $types');

      for (final name in numeric) {
        final allowed = _allowedNumericNames.contains(name) && hasStringSibling;
        if (!allowed) {
          violations.add('$key: placeholder «$name» من نوع رقمي بيتحط خام '
              '(الأنواع: $types)');
        }
      }
    }

    // بنطبع الجدول دايمًا عشان المسح يبان في اللوج مش يتخبى.
    for (final row in table) {
      debugPrint('L10N-SWEEP $row');
    }
    expect(violations, isEmpty,
        reason: 'نصوص عربية فيها رقم خام — استخدم type: String وابعت '
            'الرقم منسّق بـl10n.digits():\n${violations.join('\n')}');
  });

  test('العربي بيطلع أرقام عربية-هندية في كل رسالة فيها رقم', () async {
    final ar = await AppLocalizations.delegate.load(const Locale('ar'));
    for (final n in <int>[0, 1, 2, 3, 5, 11, 12, 99]) {
      final texts = <String>[
        ar.tasbihCycles(ar.digits(n)),
        ar.downloadsCount(n, ar.digits(n)),
        ar.addedToPlaylist(ar.digits(n)),
        ar.downloadSurahTitle(ar.digits(n)),
      ];
      for (final t in texts) {
        expect(RegExp(r'[0-9]').hasMatch(t), isFalse,
            reason: 'رقم لاتيني في «$t» عند n=$n');
      }
    }
  });

  test('الإنجليزي بيفضل لاتيني — التنسيق حسب اللغة مش تحويل أعمى', () async {
    final en = await AppLocalizations.delegate.load(const Locale('en'));
    expect(en.tasbihCycles(en.digits(12)), 'Rounds: 12');
    expect(en.downloadSurahTitle(en.digits(2)), 'Surah 2');
  });
}

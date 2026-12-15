/// عزل المقاطع اللاتينية جوه نص عربي.
///
/// المشكلة (١٥ ديسمبر ٢٠٢٦): في «عن التطبيق» الفاصلة العربية كانت بتطلع في
/// أول السطر — «،OpenDua v0.0.4» — لأن الفاصلة بتاخد اتجاه الحرف القوي اللي
/// بعدها (لاتيني = LTR) في السياق العربي. الحل: نحوط كل مقطع لاتيني بـ
/// Unicode isolate (U+2066 … U+2069) فيفضل السياق العربي حول الفاصلة.
library;

const String _isolateStart = '\u2066';
const String _isolateEnd = '\u2069';

/// يلفّ كل مقطع لاتيني (حروف لاتينية وأرقام ورموز شائعة) في isolate.
///
/// النص العربي ما بيتغيّرش، والنص اللي مافيهوش لاتيني بيرجع زي ما هو.
String isolateLatin(String text) {
  if (text.isEmpty) return text;
  final pattern = RegExp(
    r"[A-Za-z0-9][A-Za-z0-9 .,:;'’/&+_()\-]*[A-Za-z0-9)]|[A-Za-z0-9]",
  );
  final isolated = text.replaceAllMapped(
    pattern,
    (match) => '$_isolateStart${match[0]}$_isolateEnd',
  );
  // الفاصلة اللي بعد مقطع لاتيني بتلزق فيه شكليًا، فبنحط بعدها علامة RLM
  // عشان تروح مع النص العربي اللي بعدها.
  return isolated.replaceAll('$_isolateEnd،', '$_isolateEnd،\u200F');
}

/// إصلاح اتجاه مراجع الآيات في النص العربي وقت العرض.
///
/// عيب R4-٦ (١١ ديسمبر ٢٠٢٦): المراجع زي «[البقرة: ٢٥٥]» كانت بتظهر في
/// الواجهة بترتيب مقلوب («].البقرة: ٢٥٥[») لأن الأقواس والنقطة محايدة اتجاهيًا
/// وجنبها أرقام، فخوارزمية bidi بتعيد ترتيبها.
///
/// الحل: نلف المرجع كله في عزل اتجاهي (RLI…PDI) وقت **العرض** فقط. النص
/// المخزَّن في `assets/azkar/azkar-en.json` ما بيتغيّرش ولا حرف، احترامًا لقاعدة
/// إن النصوص الدينية تُعرض كما وردت.
String isolateVerseReferences(String text) {
  const rli = '\u2067';
  const pdi = '\u2069';
  final buffer = StringBuffer();
  var inRef = false;
  for (final rune in text.runes) {
    if (rune == 0x005B) {
      // [
      inRef = true;
      buffer.write(rli);
      buffer.writeCharCode(rune);
      continue;
    }
    if (rune == 0x005D) {
      // ]
      buffer.writeCharCode(rune);
      if (inRef) {
        buffer.write(pdi);
        inRef = false;
      }
      continue;
    }
    buffer.writeCharCode(rune);
  }
  // قوس مفتوح بلا إغلاق: نقفل العزل عشان النص ما يتأثرش.
  if (inRef) buffer.write(pdi);
  return buffer.toString();
}

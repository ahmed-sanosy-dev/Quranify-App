import 'package:flutter/foundation.dart';

/// جسر واحد لطلب الانتقال بين تبويبات القشرة من صفحة مدفوعة.
///
/// ١٦ ديسمبر ٢٠٢٦: صفحة القراءة بتتفتح بـ`MaterialPageRoute` فوق القشرة،
/// فمش شايفة `_selectTabIndex` اللي جوه State بتاعة `main.dart`. الشريط
/// اللي بيتحط جواها لازم ينقّل زي شريط القشرة بالظبط، والطريق الوحيد:
/// القشرة بتسمع الجسر ده، والشريط بيكتب فيه. **مفيش طريق تاني** — لو حد
/// نادَى `setState` من مكان تاني يبقى فيه مصدرين للتبويب، والعيب بيرجع.
class TarteelTabBridge {
  /// الطلب الحالي: رقم التبويب المطلوب، أو `null` لو مفيش طلب معلّق.
  final ValueNotifier<int?> request = ValueNotifier<int?>(null);

  /// الصفحة المدفوعة بتطلب تبويب.
  void ask(int index) => request.value = index;

  /// القشرة بتاخد الطلب وتصفّره، عشان مايتنفّذش مرتين.
  void consume() => request.value = null;
}

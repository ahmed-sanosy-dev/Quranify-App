// خطأ نص المصحف وحالة التحميل بقوا من لغة الأسطح: صندوق ١٦٨ واحد للاتنين.
//
// ليه ده مسار فشل حقيقي (مش حالة مخترعة): `QuranRepository.load()` بيرمي
// FormatException/StateError لو ملف المصحف المضمّن ناقص أو مخرّب، والصفحة
// كانت بتعرض «تعذّر تحميل نص المصحف» كنص أحمر بلا أي طريقة للمحاولة تاني.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/pages/mushaf_page.dart';
import 'package:quran_fi/services/quran_repository.dart';

/// مستودع بيرمي أول مرة (أصل مخرّب) وبينجح بعد كده.
class _FlakyRepository extends QuranRepository {
  _FlakyRepository({this.succeedAfter = 99});

  final int succeedAfter;
  int calls = 0;

  @override
  Future<QuranMushaf> load() async {
    calls++;
    if (calls <= succeedAfter) {
      throw const FormatException('سطر غير متوقع في نص المصحف');
    }
    return const QuranRepository().load();
  }
}

void main() {
  testWidgets('فشل تحميل المصحف: صندوق ١٦٨ بزرار «إعادة المحاولة»',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _FlakyRepository();
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MushafPage(repository: repository),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(SurfaceStateBox), findsOneWidget,
        reason: 'الخطأ مش في صندوق الحالة');
    expect(tester.getSize(find.byType(SurfaceStateBox)).height,
        SurfaceTokens.stateBoxHeight);
    expect(find.text('تعذّر تحميل نص المصحف'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget,
        reason: 'مفيش طريقة للمحاولة تاني — كان نص أحمر بلا زرار');

    // إعادة المحاولة بتعيد القراءة فعلاً.
    final before = repository.calls;
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pump();
    expect(repository.calls, greaterThan(before),
        reason: 'الزرار مابيعيدش القراءة');
  });
}

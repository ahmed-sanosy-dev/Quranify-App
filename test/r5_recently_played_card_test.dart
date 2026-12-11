// R5-٢ (١١ ديسمبر ٢٠٢٦): بطاقة «آخر ما شغّلت» في الرئيسية كانت بتعرض
// «الفاتحة / Al-Fatihah» فوق بعض، عكس باقي بطاقات الرئيسية اللي عربية بالكامل.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_fi/components/recently_played_card.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/models/surah.dart';
import 'package:quran_fi/themes/tarteel_theme.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

void main() {
  final fatiha = Surah(id: 1, title: 'Al-Fatihah', arabicTitle: 'الفاتحة');

  testWidgets('بطاقة «آخر ما شغّلت» عربية بالكامل', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('ar'),
      theme: buildTarteelTheme(
        palette: TarteelTokens.dark,
        brightness: Brightness.dark,
      ),
      home: Scaffold(body: RecentlyPlayedCard(surah: fatiha)),
    ));
    await tester.pump();

    expect(find.text('الفاتحة'), findsOneWidget);
    expect(find.text('Al-Fatihah'), findsNothing);
  });
}

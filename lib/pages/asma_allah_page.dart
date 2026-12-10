import 'package:flutter/material.dart';
import 'package:quran_fi/consts/asma_allah.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// أسماء الله الحسنى: قائمة ٩٩ اسمًا، والضغط على الاسم يفتح معناه.
///
/// الأرقام عربية هندية زي صفحات المصحف والتفسير. المحتوى مكتوب لترتيل
/// (انظر إسناده في `lib/consts/asma_allah.dart`) ولا يستخدم أي صورة أو خط
/// مرخّص: خط النظام بس.
class AsmaAllahPage extends StatefulWidget {
  const AsmaAllahPage({super.key});

  @override
  State<AsmaAllahPage> createState() => _AsmaAllahPageState();
}

class _AsmaAllahPageState extends State<AsmaAllahPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final items = searchAsma(_query);
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('أسماء الله الحسنى')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TarteelTokens.spaceLg,
              TarteelTokens.spaceSm,
              TarteelTokens.spaceLg,
              TarteelTokens.spaceSm,
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'دوّر على اسم أو معنى',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Text(
                      'مفيش اسم بالبحث ده',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        color: colors.outline,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      TarteelTokens.spaceLg,
                      0,
                      TarteelTokens.spaceLg,
                      TarteelTokens.spaceXl,
                    ),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => Divider(
                      color: colors.outline.withValues(alpha: 0.2),
                      height: 1,
                    ),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Text(
                          HijriDate.toArabicDigits(item.number),
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            color: colors.outline,
                          ),
                        ),
                        title: Text(
                          item.name,
                          style: TextStyle(
                            fontFamily: TarteelTokens.headingFontFamily,
                            fontSize: 19,
                            color: colors.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          item.meaning,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            height: 1.5,
                            color: colors.outline,
                          ),
                        ),
                        onTap: () => _showDetail(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showDetail(AsmaName item) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => AsmaDetailPage(item: item)),
    );
  }
}

/// تفصيل اسم واحد: الاسم بخط كبير، رقمه، ومعناه.
class AsmaDetailPage extends StatelessWidget {
  const AsmaDetailPage({super.key, required this.item});

  final AsmaName item;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('اسم من أسماء الله')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
        ),
        children: [
          Center(
            child: Text(
              item.name,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: TarteelTokens.headingFontFamily,
                fontSize: 44,
                fontWeight: FontWeight.w600,
                color: colors.primary,
              ),
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          Center(
            child: Text(
              'الاسم رقم ${HijriDate.toArabicDigits(item.number)} من ٩٩',
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 13,
                color: colors.outline,
              ),
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXl),
          Text(
            'المعنى',
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            item.meaning,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 18,
              height: 1.8,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXl),
          Text(
            'الأسماء التسعة والتسعون ألفاظها ثابتة، والمعاني المختصرة مكتوبة '
            'لترتيل من المعاني المتعارف عليها.',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              height: 1.6,
              color: colors.outline,
            ),
          ),
        ],
      ),
    );
  }
}

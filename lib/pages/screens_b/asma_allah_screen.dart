import 'package:flutter/material.dart';
import 'package:quran_fi/consts/asma_allah.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// الأسماء الحسنى — تصميم `asma_*` (٦ فريمات).
///
/// الشكل من الفريم: رأس بسطر عدّ «٨ اسمًا · من ٩٩»، وحقل بحث، وشبكة عمودين
/// (خلية نصف قطر ١٦، الاسم بخط Amiri ذهبي ٢٢، والمعنى تحته ١١ خافت).
///
/// **الاسم بخط Amiri** لأنه نص عربي شرعي بيتقرا لوحده، مش واجهة.
///
/// الضغط على خلية بيفتح **ورقة سفلية ملزوقة في القاع** بالمعنى كامل — الورقة
/// على قد محتواها، والفاضي فوقها.
class AsmaAllahScreenB extends StatefulWidget {
  const AsmaAllahScreenB({super.key, this.load, this.onBack});

  /// مصدر الأسماء. الافتراضي: `asmaAllah` المخزّنة مع التطبيق.
  final Future<List<AsmaName>> Function()? load;

  final VoidCallback? onBack;

  @override
  State<AsmaAllahScreenB> createState() => _AsmaAllahScreenBState();
}

class _AsmaAllahScreenBState extends State<AsmaAllahScreenB>
    with SbLoadMixin<AsmaAllahScreenB, List<AsmaName>> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  Future<List<AsmaName>> loadData() =>
      widget.load?.call() ?? Future<List<AsmaName>>.value(asmaAllah);

  @override
  bool isEmptyData(List<AsmaName> value) => value.isEmpty;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<AsmaName> get _visible {
    final List<AsmaName> all = sbValue ?? const <AsmaName>[];
    if (_query.trim().isEmpty) return all;
    return searchAsma(_query);
  }

  void _clearSearch() {
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final List<AsmaName> all = sbValue ?? const <AsmaName>[];
    final List<AsmaName> visible = _visible;
    final bool noMatch = sbPhase == SbPhase.ready && visible.isEmpty;
    return SbScreen(
      title: SbStrings.asmaTitle,
      subtitle: switch (sbPhase) {
        SbPhase.loading => SbStrings.asmaLoadingSubtitle,
        SbPhase.error => SbStrings.asmaErrorSubtitle,
        SbPhase.empty => SbStrings.asmaEmptySubtitle,
        SbPhase.ready =>
          noMatch ? SbStrings.asmaEmptySubtitle : SbStrings.asmaLabel(
              visible.length,
              all.length,
            ),
      },
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (sbPhase != SbPhase.loading && sbPhase != SbPhase.error)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceMd,
              ),
              child: SbSearchField(
                hint: SbStrings.asmaSearchHint,
                controller: _controller,
                onChanged: (String value) => setState(() => _query = value),
                onClear: _clearSearch,
              ),
            ),
          Expanded(
            child: switch (sbPhase) {
              SbPhase.loading => const SbLoadingView(rows: 4, rowHeight: 92),
              SbPhase.error => SbErrorView(
                  title: SbStrings.asmaErrorTitle,
                  hint: SbStrings.asmaErrorHint,
                  onRetry: () => setState(reload),
                ),
              SbPhase.empty => SbEmptyView(
                  icon: Icons.search_off,
                  title: SbStrings.asmaEmptyTitle,
                  hint: SbStrings.asmaEmptyHint,
                  action: SbPrimaryButton(
                    label: SbStrings.asmaEmptyAction,
                    icon: Icons.close,
                    onPressed: _clearSearch,
                  ),
                ),
              SbPhase.ready => noMatch
                  ? SbEmptyView(
                      icon: Icons.search_off,
                      title: SbStrings.asmaEmptyTitle,
                      hint: SbStrings.asmaEmptyHint,
                      action: SbPrimaryButton(
                        label: SbStrings.asmaEmptyAction,
                        icon: Icons.close,
                        onPressed: _clearSearch,
                      ),
                    )
                  : _AsmaGrid(items: visible),
            },
          ),
        ],
      ),
    );
  }
}

class _AsmaGrid extends StatelessWidget {
  const _AsmaGrid({required this.items});

  final List<AsmaName> items;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceMd,
        TarteelTokens.spaceSm,
        TarteelTokens.spaceMd,
        TarteelTokens.spaceXl,
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 104,
      ),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int index) =>
          _AsmaCell(item: items[index]),
    );
  }
}

class _AsmaCell extends StatelessWidget {
  const _AsmaCell({required this.item});

  final AsmaName item;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Semantics(
      button: true,
      label: '${item.name}: ${item.meaning}',
      child: Material(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        child: InkWell(
          onTap: () => showSbBottomSheet(
            context,
            title: item.name,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  item.meaning,
                  style: sbBody(context, size: 14),
                ),
                const SizedBox(height: TarteelTokens.spaceSm),
                // «الاسم رقم ٣ من ٩٩» — كان في تفصيل الشاشة القديمة واتشال.
                Text(
                  SbStrings.asmaNumber(item.number),
                  key: const ValueKey<String>('sb-asma-number'),
                  style: sbCaption(context),
                ),
                const SizedBox(height: TarteelTokens.spaceSm),
                Text(
                  SbStrings.asmaMeaning,
                  style: sbSectionLabel(context),
                ),
              ],
            ),
          ),
          borderRadius: BorderRadius.circular(kSbCardRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(kSbCardRadius),
              border: Border.all(color: palette.lineColor),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // **مش نص مصحف:** أسماء الله الحسنى بتتعرض بحجم كبير،
                  // وAmiri بيسيب حركاتها طايرة (اتقاس على كارت الآية).
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 22,
                    height: 1.5,
                    color: palette.gold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.meaning,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: sbCaption(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

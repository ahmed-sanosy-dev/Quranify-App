import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/services/hadith_repository.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// الأحاديث — تصميم `hadith_*` (٦ فريمات).
///
/// الشكل من الفريم: رأس بسطر عدّ، وحقل بحث، وبطاقة لكل حديث — وسم المجموعة
/// بالذهبي فوق، ونص الحديث بخط Amiri ١٧ مبرَّر، وسطر سفلي فيه المصدر وزر
/// «نسخ».
///
/// **نص الحديث بخط Amiri** مش خط الواجهة: هو نص بيتقرا لوحده.
class HadithScreenB extends StatefulWidget {
  const HadithScreenB({super.key, this.load, this.onBack});

  /// مصدر المكتبة. الافتراضي: `HadithRepository` (الملف المخزّن مع التطبيق).
  final Future<HadithLibrary> Function()? load;

  final VoidCallback? onBack;

  @override
  State<HadithScreenB> createState() => _HadithScreenBState();
}

class _HadithScreenBState extends State<HadithScreenB>
    with SbLoadMixin<HadithScreenB, HadithLibrary> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  Future<HadithLibrary> loadData() =>
      widget.load?.call() ?? const HadithRepository().load();

  @override
  bool isEmptyData(HadithLibrary value) => value.items.isEmpty;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<HadithItem> get _visible {
    final HadithLibrary? library = sbValue;
    if (library == null) return const <HadithItem>[];
    if (_query.trim().isEmpty) return library.items;
    return library.search(_query);
  }

  void _clearSearch() {
    _controller.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final HadithLibrary? library = sbValue;
    final List<HadithItem> items = _visible;
    final bool noMatch = sbPhase == SbPhase.ready && items.isEmpty;
    final String topics = library == null
        ? ''
        : library.collections
            .map((HadithCollection c) => c.name)
            .take(2)
            .join(' · ');
    return SbScreen(
      title: SbStrings.hadithTitle,
      subtitle: switch (sbPhase) {
        SbPhase.loading => SbStrings.hadithLoadingSubtitle,
        SbPhase.error => SbStrings.hadithErrorSubtitle,
        SbPhase.empty => SbStrings.hadithEmptySubtitle,
        SbPhase.ready => noMatch
            ? SbStrings.hadithEmptySubtitle
            : SbStrings.hadithLabel(items.length, topics),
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
                hint: SbStrings.hadithSearchHint,
                controller: _controller,
                onChanged: (String value) => setState(() => _query = value),
                onClear: _clearSearch,
              ),
            ),
          Expanded(
            child: switch (sbPhase) {
              SbPhase.loading => const SbLoadingView(rows: 2, rowHeight: 120),
              SbPhase.error => SbErrorView(
                  title: SbStrings.hadithErrorTitle,
                  hint: SbStrings.hadithErrorHint,
                  onRetry: () => setState(reload),
                  secondary: SbGhostButton(
                    label: SbStrings.hadithErrorSecondary,
                    icon: Icons.offline_pin_outlined,
                    onPressed: () => setState(reload),
                  ),
                ),
              SbPhase.ready when noMatch => SbEmptyView(
                  icon: Icons.menu_book_outlined,
                  title: SbStrings.hadithEmptyTitle,
                  hint: SbStrings.hadithEmptyHint,
                  action: SbPrimaryButton(
                    label: SbStrings.hadithEmptyAction,
                    icon: Icons.list,
                    onPressed: _clearSearch,
                  ),
                ),
              SbPhase.empty => SbEmptyView(
                  icon: Icons.menu_book_outlined,
                  title: SbStrings.hadithEmptyTitle,
                  hint: SbStrings.hadithEmptyHint,
                  action: SbPrimaryButton(
                    label: SbStrings.hadithEmptyAction,
                    icon: Icons.list,
                    onPressed: () => setState(reload),
                  ),
                ),
              SbPhase.ready => ListView.separated(
                  padding: const EdgeInsets.fromLTRB(
                    TarteelTokens.spaceMd,
                    TarteelTokens.spaceSm,
                    TarteelTokens.spaceMd,
                    TarteelTokens.spaceXl,
                  ),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (BuildContext context, int index) => _HadithCard(
                    item: items[index],
                    collectionName: library?.collectionName(
                          items[index].collectionId,
                        ) ??
                        items[index].collectionId,
                  ),
                ),
            },
          ),
        ],
      ),
    );
  }
}

class _HadithCard extends StatelessWidget {
  const _HadithCard({required this.item, required this.collectionName});

  final HadithItem item;
  final String collectionName;

  Future<void> _copy(BuildContext context) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: item.text));
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          SbStrings.hadithCopied,
          style: TextStyle(fontFamily: TarteelTokens.bodyFontFamily),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(kSbCardRadius),
        border: Border.all(color: palette.lineColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            collectionName,
            style: sbSectionLabel(context, color: palette.gold),
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            item.text,
            textAlign: TextAlign.justify,
            style: sbQuran(context).copyWith(fontSize: 17),
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          Divider(height: 1, thickness: 1, color: palette.lineColor),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  SbStrings.hadithNumber(item.number),
                  style: sbCaption(context),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: kSbMinTapTarget,
                  minWidth: kSbMinTapTarget,
                ),
                child: TextButton.icon(
                  onPressed: () => _copy(context),
                  style: TextButton.styleFrom(
                    foregroundColor: palette.accent,
                    minimumSize: const Size(kSbMinTapTarget, kSbMinTapTarget),
                    textStyle: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  icon: const Icon(Icons.copy_all_outlined, size: 15),
                  label: const Text(SbStrings.hadithCopy),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

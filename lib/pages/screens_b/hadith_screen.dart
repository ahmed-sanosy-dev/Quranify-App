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

  /// الباب المختار — `null` = «الكل». الفلتر ده كان في الشاشة القديمة.
  String? _collectionId;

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
    return library.search(_query, collectionId: _collectionId);
  }

  void _clearSearch() {
    _controller.clear();
    setState(() => _query = '');
  }

  /// نافذة «مصدر الأحاديث» — كانت في الشاشة القديمة واتشالت.
  /// النص ده شرط ترخيص (Unlicense + مصدر البيانات)، مش محتوى اختياري.
  Future<void> _showSource(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
          SbStrings.hadithSourceTitle,
          style: TextStyle(fontFamily: TarteelTokens.headingFontFamily),
        ),
        content: Text(
          '${SbStrings.hadithSourceLine(HadithRepository.sourceName, HadithRepository.licence)}'
          '\n${SbStrings.hadithSourceNote}',
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 13,
            height: 1.7,
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text(SbStrings.ok),
          ),
        ],
      ),
    );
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
      actions: <Widget>[
        SbIconButton(
          icon: Icons.info_outline,
          tooltip: SbStrings.hadithSource,
          onPressed: () => _showSource(context),
        ),
      ],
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
          if (sbPhase == SbPhase.ready && library != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SizedBox(
                height: kSbMinTapTarget,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: TarteelTokens.spaceMd,
                  ),
                  children: <Widget>[
                    _TopicChip(
                      label: SbStrings.hadithAllTopics,
                      selected: _collectionId == null,
                      onTap: () => setState(() => _collectionId = null),
                    ),
                    for (final HadithCollection c in library.collections)
                      _TopicChip(
                        label: c.name,
                        selected: _collectionId == c.id,
                        onTap: () => setState(() => _collectionId = c.id),
                      ),
                  ],
                ),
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

/// شريحة باب: «الكل» + أسماء المجموعات — الفلتر اللي كان في الشاشة القديمة.
class _TopicChip extends StatelessWidget {
  const _TopicChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.tarteelPalette;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: kSbMinTapTarget),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: selected ? palette.accent : palette.surface,
              borderRadius: BorderRadius.circular(kSbCardRadius),
              border: Border.all(
                color: selected ? palette.accent : palette.lineColor,
              ),
            ),
            child: Text(
              label,
              style: sbCaption(context).copyWith(
                fontWeight: FontWeight.w700,
                color: selected ? palette.background : palette.text,
              ),
            ),
          ),
        ),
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
            style: sbHadithBody(context),
          ),
          const SizedBox(height: TarteelTokens.spaceSm),
          Divider(height: 1, thickness: 1, color: palette.lineColor),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      SbStrings.hadithNumber(item.number),
                      style: sbCaption(context),
                    ),
                    // سطر المصدر والترخيص تحت كل حديث — شرط ترخيص.
                    Text(
                      SbStrings.hadithSourceOnly(HadithRepository.sourceName),
                      // ١١ هو أرضية المشروع (text_size_sweep_test) — مش أقل.
                      style: sbCaption(context),
                    ),
                  ],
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

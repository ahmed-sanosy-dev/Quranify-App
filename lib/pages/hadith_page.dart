import 'package:flutter/material.dart';
import 'package:quran_fi/services/hadith_repository.dart';
import 'package:quran_fi/services/hijri_date.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// قسم الأحاديث: قائمة وبحث في ١٩١١ حديثًا مخزّنة مع التطبيق.
///
/// التشغيل بلا إنترنت: الملف `assets/hadith/hadith.json` جوه الـAPK، فالقسم
/// بيفتح ويبحث ويقرأ كامل بدون شبكة. النصوص منقولة حرفيًا من المصدر بلا أي
/// تعديل، والإسناد ظاهر في الترويسة وصفحة الحديث.
class HadithPage extends StatefulWidget {
  const HadithPage({super.key, this.repository});

  final HadithRepository? repository;

  @override
  State<HadithPage> createState() => _HadithPageState();
}

class _HadithPageState extends State<HadithPage> {
  late final HadithRepository _repository =
      widget.repository ?? const HadithRepository();
  final TextEditingController _controller = TextEditingController();
  Future<HadithLibrary>? _libraryFuture;
  String _query = '';
  String? _collectionId;

  @override
  void initState() {
    super.initState();
    _libraryFuture = _repository.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(
        title: const Text('الأحاديث'),
        actions: [
          IconButton(
            tooltip: 'المصدر',
            icon: const Icon(Icons.info_outline),
            onPressed: () => _showSource(context),
          ),
        ],
      ),
      body: FutureBuilder<HadithLibrary>(
        future: _libraryFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'تعذّر تحميل الأحاديث',
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  color: colors.error,
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final library = snapshot.data!;
          final items = library.search(_query, collectionId: _collectionId);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  TarteelTokens.spaceLg,
                  TarteelTokens.spaceSm,
                  TarteelTokens.spaceLg,
                  TarteelTokens.spaceSm,
                ),
                child: TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    hintText: 'دوّر في نص الحديث',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _controller.clear();
                              setState(() => _query = '');
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(TarteelTokens.radiusSm),
                    ),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: TarteelTokens.spaceLg),
                child: Wrap(
                  spacing: TarteelTokens.spaceXs,
                  runSpacing: TarteelTokens.spaceXs,
                  children: [
                    _chip(context, label: 'الكل', id: null),
                    for (final collection in library.collections)
                      _chip(
                        context,
                        label: collection.name,
                        id: collection.id,
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  TarteelTokens.spaceLg,
                  TarteelTokens.spaceSm,
                  TarteelTokens.spaceLg,
                  0,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${HijriDate.toArabicDigits(items.length)} حديث',
                        style: TextStyle(
                          fontFamily: TarteelTokens.bodyFontFamily,
                          fontSize: 12,
                          color: colors.outline,
                        ),
                      ),
                    ),
                    Text(
                      'يعمل بدون إنترنت',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 11,
                        color: colors.outline,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          'مفيش حديث بالبحث ده',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            color: colors.outline,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          TarteelTokens.spaceLg,
                          TarteelTokens.spaceSm,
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
                              _preview(item.text),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: TarteelTokens.bodyFontFamily,
                                fontSize: 14,
                                height: 1.6,
                                color: colors.onSurface,
                              ),
                            ),
                            subtitle: Text(
                              library.collectionName(item.collectionId),
                              style: TextStyle(
                                fontFamily: TarteelTokens.bodyFontFamily,
                                fontSize: 11,
                                color: colors.outline,
                              ),
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => HadithDetailPage(
                                  item: item,
                                  collectionName:
                                      library.collectionName(item.collectionId),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _chip(BuildContext context, {required String label, String? id}) {
    final colors = Theme.of(context).colorScheme;
    final selected = _collectionId == id;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 11,
          // ١٦ ديسمبر ٢٠٢٦: الشيب المختار كان بياخد `colors.surface` كلون
          // نص، وخلفيته نفس العائلة — فاسم الفلتر المختار كان مستحيل يتقري
          // (نسبة ١٫٠٠، اتقاست بالبكسل في تدقيق التباين). الشيب المختار
          // بيعرّف نفسه بالخلفية والعلامة، مش بقلب لون النص.
          color: colors.onSurface,
        ),
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selected: selected,
      onSelected: (_) => setState(() => _collectionId = id),
    );
  }

  static String _preview(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return compact.length > 140 ? '${compact.substring(0, 140)}…' : compact;
  }

  void _showSource(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('مصدر الأحاديث'),
        content: Text(
          'النصوص من ${HadithRepository.sourceName}\n'
          '${HadithRepository.sourceUrl}\n'
          'الترخيص: ${HadithRepository.licence}\n\n'
          'الملف مخزّن مع التطبيق، فالقسم يعمل بدون إنترنت.',
          style: const TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            height: 1.6,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('تمام'),
          ),
        ],
      ),
    );
  }
}

/// صفحة الحديث كامل: النص بلا اقتطاع، ورقمه وكتابه، والإسناد.
class HadithDetailPage extends StatelessWidget {
  const HadithDetailPage({
    super.key,
    required this.item,
    required this.collectionName,
  });

  final HadithItem item;
  final String collectionName;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar:
          AppBar(title: Text('حديث ${HijriDate.toArabicDigits(item.number)}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          TarteelTokens.spaceLg,
          TarteelTokens.spaceMd,
          TarteelTokens.spaceLg,
          TarteelTokens.spaceXl,
        ),
        children: [
          Text(
            collectionName,
            style: TextStyle(
              fontFamily: TarteelTokens.headingFontFamily,
              fontSize: 13,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceMd),
          SelectableText(
            item.text,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 17,
              height: 2.0,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: TarteelTokens.spaceXl),
          Divider(color: colors.outline.withValues(alpha: 0.3)),
          const SizedBox(height: TarteelTokens.spaceSm),
          Text(
            'المصدر: ${HadithRepository.sourceName} — '
            '${HadithRepository.licence}. النص منقول كما هو بلا تعديل.',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 11,
              height: 1.6,
              color: colors.outline,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/pages/mushaf_pages_page.dart';
import 'package:quran_fi/services/mushaf_pages.dart';
import 'package:quran_fi/services/quran_repository.dart';
import 'package:quran_fi/services/quran_search.dart';
import 'package:quran_fi/components/modal_sheet_player.dart';
import 'package:quran_fi/components/surface_language.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// فهرس المصحف النصي: ١١٤ سورة من نص تنزيل، مع بحث بالاسم أو داخل الآيات.
class MushafPage extends StatefulWidget {
  const MushafPage({
    super.key,
    this.repository = const QuranRepository(),
    this.initialSurah,
    this.initialAyah,
    this.pagesLoader,
  });

  /// تحميل تقسيم المصحف — حقن للاختبارات، وإلا بيحمّل من الأصل.
  final Future<MushafPages> Function()? pagesLoader;

  final QuranRepository repository;

  /// سورة/آية تفتح الشاشة عليها (جاية من الودجت). فاضية = الفهرس العادي.
  final int? initialSurah;
  final int? initialAyah;

  @override
  State<MushafPage> createState() => _MushafPageState();
}

enum _MushafMode { surahs, verses }

class _MushafPageState extends State<MushafPage> {
  final QuranSearch _search = QuranSearch();
  final TextEditingController _controller = TextEditingController();

  QuranMushaf? _mushaf;
  Object? _error;
  String _query = '';
  _MushafMode _mode = _MushafMode.surahs;
  List<QuranSearchHit> _hits = const <QuranSearchHit>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// فتحنا آية الودجت مرة واحدة بس (مش مع كل إعادة بناء).
  bool _openedInitial = false;

  Future<void> _load() async {
    try {
      final mushaf = await widget.repository.load();
      if (!mounted) return;
      setState(() => _mushaf = mushaf);
      _openInitialVerse(mushaf);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error);
    }
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value;
      _hits = _mode == _MushafMode.verses && _mushaf != null
          ? _search.search(_mushaf!, value)
          : const <QuranSearchHit>[];
    });
  }

  void _setMode(_MushafMode mode) {
    setState(() {
      _mode = mode;
      _hits = mode == _MushafMode.verses && _mushaf != null
          ? _search.search(_mushaf!, _query)
          : const <QuranSearchHit>[];
    });
  }

  /// يحوّل الأرقام العربية الهندية والفارسية لاتينية، عشان «١٨» تلاقي الكهف
  /// زي «18» (عيب R1-ب٢).
  static String latinDigits(String input) => input.replaceAllMapped(
        RegExp(r'[٠-٩۰-۹]'),
        (m) {
          final code = m[0]!.codeUnitAt(0);
          return code >= 0x06F0 ? '${code - 0x06F0}' : '${code - 0x0660}';
        },
      );

  List<QuranSurah> _filteredSurahs(QuranMushaf mushaf) {
    final raw = _query.trim();
    if (raw.isEmpty) return mushaf.surahs;
    final digits = latinDigits(raw);
    final normalized = QuranSearch.normalize(raw);
    return mushaf.surahs.where((s) {
      if (s.index.toString() == digits) return true;
      if (s.name.contains(raw)) return true;
      if (normalized.isNotEmpty &&
          QuranSearch.normalize(s.name).contains(normalized)) {
        return true;
      }
      return s.transliteration.toLowerCase().contains(digits.toLowerCase());
    }).toList();
  }

  Widget _emptyState(String message) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(TarteelTokens.spaceLg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off, size: 40, color: colors.outline),
          const SizedBox(height: TarteelTokens.spaceSm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              color: colors.outline,
            ),
          ),
        ],
      ),
    );
  }

  /// يفتح صفحة القراءة على آية الودجت اللي المستخدم داس عليها.
  ///
  /// عيب (١٢ ديسمبر ٢٠٢٦، قياس المحاكي): الضغط على الودجت كان بيفتح التطبيق
  /// على شاشته الافتراضية («الختمة») لأن الـintent ما كانش شايل سورة ولا آية.
  void _openInitialVerse(QuranMushaf mushaf) {
    if (_openedInitial) return;
    final surahId = widget.initialSurah;
    if (surahId == null) return;
    final surah = mushaf.surah(surahId);
    if (surah == null) return;
    _openedInitial = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _open(mushaf, surah, focusAyah: widget.initialAyah);
    });
  }

  Future<void> _open(QuranMushaf mushaf, QuranSurah surah,
      {int? focusAyah}) async {
    // نفس سطح §١٩ اللي التبويب بيفتحه — مش سطح السورة المبسّط.
    MushafPages pages;
    try {
      pages = await (widget.pagesLoader ?? () => MushafPages.load(mushaf: mushaf))();
    } catch (_) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(l10n.openSurahFailed),
          action: SnackBarAction(
            label: l10n.retry,
            onPressed: () => _open(mushaf, surah, focusAyah: focusAyah),
          ),
        ));
      return;
    }
    if (!mounted) return;
    final page = pages.pageOfVerse(surah.index, focusAyah ?? 1);
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        transitionDuration: TarteelTokens.motion,
        reverseTransitionDuration: TarteelTokens.motion,
        pageBuilder: (context, animation, secondaryAnimation) =>
            MushafPagesPage(
          mushaf: mushaf,
          pages: pages,
          initialPage: page,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: TarteelTokens.motionCurve,
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final mushaf = _mushaf;

    return Scaffold(
        backgroundColor: colors.surface,
        appBar: AppBar(
          title: const Text('المصحف'),
          actions: [
            // مدخل المصحف بالصفحات (٦٠٤ صفحة) من فهرس السور.
            if (mushaf != null)
              TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => MushafPagesPage(mushaf: mushaf),
                  ),
                ),
                icon: const Icon(Icons.auto_stories_outlined, size: 18),
                label: const Text('صفحات'),
              ),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(
              // لغة الأسطح: التحميل والخطأ في نفس الصندوق (١٦٨dp) عشان
              // القائمة ما تزقّش الشاشة لما توصل، والخطأ فيه زرار واحد.
              // ده مسار فشل حقيقي: `QuranRepository.load()` بيرمي
              // FormatException/StateError لو الأصل ناقص أو مخرّب.
              child: _error != null
                  ? Center(
                      child: SurfaceStateBox(
                        icon: Icons.sync_problem,
                        title: 'تعذّر تحميل نص المصحف',
                        actionLabel:
                            AppLocalizations.of(context).surfaceErrorRetry,
                        onAction: () {
                          setState(() => _error = null);
                          _load();
                        },
                      ),
                    )
                  : mushaf == null
                      ? Center(child: SurfaceStateBox.loading(context))
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                TarteelTokens.spaceLg,
                                TarteelTokens.spaceSm,
                                TarteelTokens.spaceLg,
                                TarteelTokens.spaceXs,
                              ),
                              child: TextField(
                                controller: _controller,
                                onChanged: _onQueryChanged,
                                textInputAction: TextInputAction.search,
                                style: TextStyle(color: colors.onSurface),
                                decoration: InputDecoration(
                                  hintText: _mode == _MushafMode.surahs
                                      ? 'ابحث باسم السورة أو رقمها'
                                      : 'ابحث داخل الآيات',
                                  hintStyle: TextStyle(
                                    color: colors.outline,
                                    fontFamily: TarteelTokens.bodyFontFamily,
                                  ),
                                  prefixIcon:
                                      Icon(Icons.search, color: colors.outline),
                                  // عيب R1-ب٣: حقل البحث كان بلا زر مسح.
                                  suffixIcon: _query.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'مسح البحث',
                                          icon: Icon(Icons.close,
                                              color: colors.outline),
                                          onPressed: () {
                                            _controller.clear();
                                            _onQueryChanged('');
                                          },
                                        ),
                                  filled: true,
                                  fillColor: Color.alphaBlend(
                                    colors.primary.withValues(alpha: 0.08),
                                    colors.surface,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(
                                        TarteelTokens.radiusMd),
                                    borderSide: BorderSide.none,
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: TarteelTokens.spaceLg,
                                vertical: TarteelTokens.spaceXs,
                              ),
                              child: Row(
                                children: [
                                  _ModeChip(
                                    label: 'السور',
                                    selected: _mode == _MushafMode.surahs,
                                    onTap: () => _setMode(_MushafMode.surahs),
                                  ),
                                  const SizedBox(width: TarteelTokens.spaceXs),
                                  _ModeChip(
                                    label: 'الآيات',
                                    selected: _mode == _MushafMode.verses,
                                    onTap: () => _setMode(_MushafMode.verses),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: _mode == _MushafMode.surahs
                                  ? _surahList(mushaf,
                                      bottomInset: _playerInset(context))
                                  : _verseResults(mushaf,
                                      bottomInset: _playerInset(context)),
                            ),
                          ],
                        ),
            ),
            // R2: تحكم صوت جوه المصحف — التلاوة كانت شغالة في الخلفية والمستخدم
            // بيقرأ وما يقدرش يوقفها. الشريط عائم فوق المحتوى مش بياخد مساحة
            // من صفحة القراءة.
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: MiniPlayerBar(),
            ),
          ],
        ));
  }

  /// ارتفاع الشريط العائم لما يكون ظاهر، عشان آخر صف في القائمة ما يتغطّاش.
  double _playerInset(BuildContext context) {
    if (!getIt.isRegistered<PageManager>()) return 0;
    final playing = getIt<PageManager>().currentSongTitleNotifier.value;
    return playing.isEmpty ? 0 : 96;
  }

  Widget _surahList(QuranMushaf mushaf, {double bottomInset = 0}) {
    final surahs = _filteredSurahs(mushaf);
    // عيب R1-ب١: بحث بلا نتيجة كان بيطلع شاشة فاضية بلا أي رسالة.
    if (surahs.isEmpty) {
      return _emptyState('مفيش سورة بالاسم أو الرقم ده');
    }
    return ListView.separated(
      // آخر صف ما يتغطّاش بالشريط العائم لما يكون ظاهر.
      padding: EdgeInsets.fromLTRB(
        TarteelTokens.spaceLg,
        0,
        TarteelTokens.spaceLg,
        TarteelTokens.spaceXl + bottomInset,
      ),
      itemCount: surahs.length,
      separatorBuilder: (_, __) =>
          const SizedBox(height: TarteelTokens.spaceXs),
      itemBuilder: (context, index) {
        final surah = surahs[index];
        return _SurahRow(
          surah: surah,
          onTap: () => _open(mushaf, surah),
        );
      },
    );
  }

  Widget _verseResults(QuranMushaf mushaf, {double bottomInset = 0}) {
    final colors = Theme.of(context).colorScheme;
    if (QuranSearch.normalize(_query).length < 2) {
      return Padding(
        padding: const EdgeInsets.all(TarteelTokens.spaceLg),
        child: Text(
          'اكتب كلمتين على الأقل للبحث في الآيات',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            color: colors.outline,
          ),
        ),
      );
    }
    if (_hits.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(TarteelTokens.spaceLg),
        child: Text(
          'لا آية فيها «$_query»',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            color: colors.outline,
          ),
        ),
      );
    }
    // عيب R1-ب٣: السقف كان ٦٠ نتيجة من غير عدّاد ولا تنبيه.
    final capped = _hits.length >= QuranSearch.defaultLimit;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            TarteelTokens.spaceLg,
            0,
            TarteelTokens.spaceLg,
            TarteelTokens.spaceXs,
          ),
          child: Text(
            capped
                ? 'أول ${arabicDigits(_hits.length)} نتيجة — زوّد كلمة في البحث لتضييق النتايج'
                : '${arabicDigits(_hits.length)} نتيجة',
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 12,
              color: colors.outline,
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: EdgeInsets.fromLTRB(
              TarteelTokens.spaceLg,
              0,
              TarteelTokens.spaceLg,
              TarteelTokens.spaceXl + bottomInset,
            ),
            itemCount: _hits.length,
            separatorBuilder: (_, __) =>
                const SizedBox(height: TarteelTokens.spaceXs),
            itemBuilder: (context, index) {
              final hit = _hits[index];
              return _HitRow(
                hit: hit,
                onTap: () => _open(
                  mushaf,
                  hit.surah,
                  focusAyah: hit.verse.ayah,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: TarteelTokens.motion,
        curve: TarteelTokens.motionCurve,
        padding: const EdgeInsets.symmetric(
          horizontal: TarteelTokens.spaceMd,
          vertical: 6,
        ),
        decoration: BoxDecoration(
          color: selected
              ? colors.primary
              : Color.alphaBlend(
                  colors.primary.withValues(alpha: 0.08),
                  colors.surface,
                ),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: TarteelTokens.bodyFontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? colors.surface : colors.onSurface,
          ),
        ),
      ),
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({required this.hit, required this.onTap});

  final QuranSearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: 0.10),
        colors.surface,
      ),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TarteelTokens.spaceMd,
            vertical: TarteelTokens.spaceSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    hit.surah.name,
                    style: TextStyle(
                      fontFamily: TarteelTokens.headingFontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: TarteelTokens.spaceXs),
                  Text(
                    'آية ${arabicDigits(hit.verse.ayah)}',
                    style: TextStyle(
                      fontFamily: TarteelTokens.bodyFontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                hit.snippet,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 15,
                  height: 1.7,
                  color: colors.onSurface.withValues(alpha: 0.86),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  const _SurahRow({required this.surah, required this.onTap});

  final QuranSurah surah;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      // تدرّج خفيف من اللون الأساسي فوق السطح: البطاقة كانت بلون مليء فضعف
      // تباين النص فوقها (ملاحظة على أول صورة، ١٠ ديسمبر).
      color: Color.alphaBlend(
        colors.primary.withValues(alpha: 0.10),
        colors.surface,
      ),
      borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TarteelTokens.spaceMd,
            vertical: TarteelTokens.spaceSm,
          ),
          child: Row(
            children: [
              _AyahBadge(text: arabicDigits(surah.index)),
              const SizedBox(width: TarteelTokens.spaceMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      surah.name,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                        color: colors.onSurface,
                      ),
                    ),
                    Text(
                      // R2: كان الاسم اللاتيني («Al-Faatiha») ظاهر هنا بعد ما
                      // اتشال من كل الأسطح التانية.
                      surah.revelationType == 'Meccan' ? 'مكية' : 'مدنية',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        color: colors.outline,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                ayahCountLabel(surah.ayahCount),
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 13,
                  color: colors.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// قطر شارة رقم السورة — الرقم بيتقاس عليه.
const double _badgeDisc = 38;

class _AyahBadge extends StatelessWidget {
  const _AyahBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    // نفس قاعدة القرص (١٦ ديسمبر ٢٠٢٦): الرقم بيتقاس على قطر القرص.
    // كان ٣٨dp والرقم ١٣sp = ٢٤٪ من القطر، زي قرص رقم الآية بالحرف.
    return Container(
      width: _badgeDisc,
      height: _badgeDisc,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: colors.primary.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: _badgeDisc * 0.74,
          fontWeight: FontWeight.w600,
          color: colors.primary,
        ),
      ),
    );
  }
}

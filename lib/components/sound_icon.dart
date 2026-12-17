import 'package:flutter/material.dart';
import 'package:quran_fi/components/sound_glyph.dart';
import 'package:quran_fi/consts/sounds.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';

/// زر صوت الطبيعة في المشغّل: بيفتح شيت من تحت فيه مستويات الصوت وشبكة
/// الأصوات. الشيت بيغطي اللي تحته (حاجز معتم) عشان مفيش عناصر تبان من تحته،
/// وله حد مستدير واحد بس من فوق.
class SoundIcon extends StatefulWidget {
  const SoundIcon({super.key});

  @override
  State<SoundIcon> createState() => _SoundIconState();
}

class _SoundIconState extends State<SoundIcon> {
  OverlayEntry? _overlayEntry;

  void _openOverlay(BuildContext context) {
    _overlayEntry?.remove();
    _overlayEntry = _createOverlayEntry(context);
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _closeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    super.dispose();
  }

  /// اسم الصوت بالعربي.
  String _soundLabel(BuildContext context, String key) {
    final label = soundLabels[key];
    if (label != null) return label;
    final l10n = AppLocalizations.of(context);
    return switch (key) {
      'rain' => l10n.soundRain,
      'beach' => l10n.soundBeach,
      _ => l10n.soundOff,
    };
  }

  OverlayEntry _createOverlayEntry(BuildContext context) {
    final pageManager = getIt<PageManager>();
    final colorScheme = Theme.of(context).colorScheme;

    return OverlayEntry(
      builder: (context) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: _closeOverlay,
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.55),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Material(
              color: colorScheme.surface,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: ValueListenableBuilder(
                    valueListenable: pageManager.currentSoundIndex,
                    builder: (context, soundIndex, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 36,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color:
                                colorScheme.onSurface.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        // الشريطين باتجاه RTL صريح: الممتلئ يبدأ من اليمين
                        // ويتحرك للشمال مع زيادة المستوى.
                        Directionality(
                          textDirection: TextDirection.rtl,
                          child: SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              activeTrackColor: colorScheme.primary,
                              // المسار الفاضي لونه واحد وثابت في الشريطين،
                              // عشان ما يبانش الشريط معلق في الهوا.
                              inactiveTrackColor:
                                  colorScheme.onSurface.withValues(alpha: 0.18),
                              disabledActiveTrackColor: Colors.transparent,
                              disabledInactiveTrackColor:
                                  colorScheme.onSurface.withValues(alpha: 0.18),
                              disabledThumbColor:
                                  colorScheme.onSurface.withValues(alpha: 0.30),
                            ),
                            child: Column(
                              children: [
                                // مستوى التلاوة
                                ValueListenableBuilder(
                                  valueListenable: pageManager.quranVolume,
                                  builder: (context, quranVolume, _) => Row(
                                    children: [
                                      Tooltip(
                                        message: AppLocalizations.of(context)
                                            .recitationVolume,
                                        child: Icon(
                                          quranVolume != 0
                                              ? Icons.record_voice_over_outlined
                                              : Icons.voice_over_off_outlined,
                                          size: 20,
                                          color: colorScheme.onSurface
                                              .withValues(alpha: 0.7),
                                        ),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value: quranVolume,
                                          onChanged: pageManager.setQuranVolume,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // مستوى صوت الطبيعة: معطّل ورمادي لو مفيش صوت مختار
                                ValueListenableBuilder(
                                  valueListenable: pageManager.soundVolume,
                                  builder: (context, soundVolume, _) => Row(
                                    children: [
                                      Tooltip(
                                        message: AppLocalizations.of(context)
                                            .natureVolume,
                                        child: Icon(
                                          Icons.waves,
                                          size: 20,
                                          color: soundIndex != 0
                                              ? colorScheme.onSurface
                                                  .withValues(alpha: 0.7)
                                              : colorScheme.onSurface
                                                  .withValues(alpha: 0.28),
                                        ),
                                      ),
                                      Expanded(
                                        child: Slider(
                                          value:
                                              soundIndex != 0 ? soundVolume : 0,
                                          onChanged: soundIndex != 0
                                              ? pageManager.setSoundVolume
                                              : null,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        // شبكة ٣×٣ بترتيب أزواج: كل زوج جنب بعض، الأصلي الأول
                        // والبديل بعده، والاسم العربي ظاهر تحت الأيقونة.
                        _soundGrid(context, pageManager, soundIndex),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _soundGrid(
    BuildContext context,
    PageManager pageManager,
    int soundIndex,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final keys = sounds.keys.toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                for (var col = 0; col < 3; col++)
                  Expanded(
                    child: _soundCell(
                      context,
                      key: soundOrder[row * 3 + col],
                      index: keys.indexOf(soundOrder[row * 3 + col]),
                      selectedIndex: soundIndex,
                      pageManager: pageManager,
                      colorScheme: colorScheme,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _soundCell(
    BuildContext context, {
    required String key,
    required int index,
    required int selectedIndex,
    required PageManager pageManager,
    required ColorScheme colorScheme,
  }) {
    final selected = index == selectedIndex;
    final tint = selected ? colorScheme.primary : colorScheme.onSurface;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        // إغلاق الشيت قبل أي حوار حتى لا يغطيه
        _closeOverlay();
        if (index != 0 && !await confirmNatureSound(context)) {
          return;
        }
        pageManager.setSoundIndex(index);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
        decoration: BoxDecoration(
          color: selected
              ? colorScheme.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            soundGlyph(key, size: 26, color: tint),
            const SizedBox(height: 4),
            Text(
              _soundLabel(context, key),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: tint,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();

    // ١٧ ديسمبر ٢٠٢٦: تدقيق الإتاحة طلع ده أصغر عنصر بيتداس ومش مقروء:
    // ٢٤×٢٤ من غير اسم. بقى هدف لمس ٤٨×٤٨ وعقدة سيمانتكس واحدة اسمها
    // «الصوت المحيط» + الصوت الشغّال دلوقتي.
    return ValueListenableBuilder(
      valueListenable: pageManager.currentSoundIndex,
      builder: (context, soundIndex, _) {
        final keys = sounds.keys.toList();
        final key = soundIndex >= 0 && soundIndex < keys.length
            ? keys[soundIndex]
            : 'empty';
        return Semantics(
          button: true,
          container: true,
          excludeSemantics: true,
          label: 'الصوت المحيط: ${_soundLabel(context, key)}',
          onTap: () => _openOverlay(context),
          child: SizedBox(
            width: 48,
            height: 48,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () => _openOverlay(context),
              child: Center(
                child: soundGlyph(
                  key,
                  size: 24,
                  color: soundIndex != 0
                      ? Theme.of(context).colorScheme.onPrimary
                      : null,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

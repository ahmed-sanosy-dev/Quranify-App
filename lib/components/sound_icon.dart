import 'package:flutter/material.dart';
import 'package:quran_fi/components/neu_box.dart';
import 'package:quran_fi/components/sound_glyph.dart';
import 'package:quran_fi/consts/sounds.dart';
import 'package:quran_fi/helper_functions.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/service_locator.dart';

class SoundIcon extends StatefulWidget {
  const SoundIcon({super.key});

  @override
  State<SoundIcon> createState() => _SoundIconState();
}

class _SoundIconState extends State<SoundIcon>
    with SingleTickerProviderStateMixin {
  bool _isExpanded = false;
  OverlayEntry? _overlayEntry;
  final GlobalKey _iconKey = GlobalKey();

  void _toggleOverlay(BuildContext context) {
    if (_isExpanded) {
      _overlayEntry?.remove();
      _overlayEntry = _createOverlayEntry(context);
      Overlay.of(context).insert(_overlayEntry!);
    } else {
      _overlayEntry?.remove();
      _overlayEntry = null;
    }
  }

  @override
  void dispose() {
    _overlayEntry?.remove();
    super.dispose();
  }

  void _closeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted) {
      setState(() => _isExpanded = false);
    }
  }

  /// اسم الصوت بالعربي من الترجمة، والفهرس صفر يعني الإيقاف.
  String _soundLabel(BuildContext context, int index) {
    final key = sounds.keys.elementAt(index);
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
    RenderBox renderBox =
        _iconKey.currentContext!.findRenderObject() as RenderBox;
    Offset position = renderBox.localToGlobal(Offset.zero);
    double iconHeight = renderBox.size.height;
    double containerWidth = 330;
    double containerHeigth = 320;

    return OverlayEntry(
      builder: (context) => Stack(
        children: [
          SizedBox(
            width: double.infinity,
            height: double.infinity,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _overlayEntry?.remove();
                  _overlayEntry = null;
                  _isExpanded = false;
                });
              },
            ),
          ),
          Positioned(
            top: position.dy - (iconHeight + containerHeigth - 20),
            left: position.dx - containerWidth / 2 + 12,
            child: NeuBox(
              child: Material(
                color: Colors.transparent,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  width: _isExpanded ? containerWidth : 0,
                  height: _isExpanded ? containerHeigth : 0,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ValueListenableBuilder(
                    valueListenable: pageManager.currentSoundIndex,
                    builder: (_, soundIndex, __) => Column(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Slider for quran volume
                        ValueListenableBuilder(
                            valueListenable: pageManager.quranVolume,
                            builder: (_, quranVolume, __) => Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Tooltip(
                                      message: AppLocalizations.of(context)
                                          .recitationVolume,
                                      child: Icon(quranVolume != 0
                                          ? Icons.record_voice_over_outlined
                                          : Icons.voice_over_off_outlined),
                                    ),
                                    Slider(
                                      activeColor: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                      value: quranVolume,
                                      onChanged: (volume) {
                                        pageManager.setQuranVolume(volume);
                                      },
                                    ),
                                  ],
                                )),

                        // Slider for sound volume
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Tooltip(
                              message: AppLocalizations.of(context)
                                  .natureVolume,
                              child: Icon(soundIndex != 0
                                  ? Icons.music_note_outlined
                                  : Icons.music_off_outlined),
                            ),
                            ValueListenableBuilder(
                                valueListenable: pageManager.soundVolume,
                                builder: (_, soundVolume, __) => Slider(
                                      activeColor: soundIndex != 0
                                          ? Theme.of(context)
                                              .colorScheme
                                              .onPrimary
                                          : Theme.of(context)
                                              .colorScheme
                                              .primary,
                                      value: soundIndex == 0 ? 0 : soundVolume,
                                      onChanged: (volume) =>
                                          pageManager.setSoundVolume(volume),
                                    )),
                          ],
                        ),

                        // Icons for different nature sounds
                        // شبكة ٣×٣: كل صوت باسمه العربي تحت الأيقونة، والاسم
                        // ظاهر مش tooltip، عشان المستخدم يفرّق بين النسخة
                        // الأصلية والنسخة الإضافية.
                        SizedBox(
                          width: 285,
                          child: Wrap(
                            alignment: WrapAlignment.spaceEvenly,
                            runSpacing: 10,
                            children: List.generate(
                              sounds.length,
                              (index) => SizedBox(
                                width: 92,
                                child: GestureDetector(
                                  onTap: () async {
                                    // إغلاق نافذة الأصوات قبل أي حوار حتى لا يغطيه
                                    _closeOverlay();
                                    if (index != 0 &&
                                        !await confirmNatureSound(context)) {
                                      return;
                                    }
                                    pageManager.setSoundIndex(index);
                                  },
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      soundGlyph(
                                        sounds.keys.elementAt(index),
                                        size: 26,
                                        color: index == soundIndex
                                            ? Theme.of(context)
                                                .colorScheme
                                                .onPrimary
                                            : null,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _soundLabel(context, index),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          height: 1.2,
                                          color: index == soundIndex
                                              ? Theme.of(context)
                                                  .colorScheme
                                                  .onPrimary
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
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

  @override
  Widget build(BuildContext context) {
    final pageManager = getIt<PageManager>();

    return Column(
      children: [
        // animated container for selecting nature sound

        // Icon showing current nature sound
        GestureDetector(
            key: _iconKey,
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
                _toggleOverlay(context);
              });
            },
            child: ValueListenableBuilder(
                valueListenable: pageManager.currentSoundIndex,
                builder: (_, soundIndex, __) => soundGlyph(
                      sounds.keys.elementAt(soundIndex),
                      size: 24,
                      color: soundIndex != 0
                          ? Theme.of(context).colorScheme.onPrimary
                          : null,
                    ))),
      ],
    );
  }
}

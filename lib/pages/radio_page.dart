import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/consts/radio_stations.dart';
import 'package:quran_fi/notifiers/play_button_notifier.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// إذاعات القرآن الكريم: ١٧٧ إذاعة بثّ مباشر من mp3quran.net.
///
/// التشغيل بنفس مشغّل التطبيق (audio_service + just_audio)، فالبثّ بيكمل في
/// الخلفية وأزرار الإشعار بتشتغل زي التلاوة. القائمة مخزّنة مع التطبيق،
/// والاتصال بالشبكة يحصل وقت التشغيل فقط. بلا حساب وبلا مفتاح.
class RadioPage extends StatefulWidget {
  const RadioPage({super.key, this.stations = radioStations});

  final List<RadioStation> stations;

  @override
  State<RadioPage> createState() => _RadioPageState();
}

class _RadioPageState extends State<RadioPage> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final pageManager =
        GetIt.I.isRegistered<PageManager>() ? GetIt.I<PageManager>() : null;
    final stations = _filtered();
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('إذاعات القرآن')),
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
              controller: _controller,
              decoration: InputDecoration(
                hintText: 'دوّر على قارئ',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          if (pageManager != null)
            ValueListenableBuilder<String>(
              // المعرّف مش الاسم: فيه ٣ إذاعات بنفس الاسم (محمود خليل الحصري)،
              // والمطابقة بالاسم كانت بتعرض الإذاعة الغلط في الشريط.
              valueListenable: pageManager.currentMediaIdNotifier,
              builder: (context, mediaId, _) {
                final station = _stationForMediaId(mediaId);
                if (station == null) return const SizedBox.shrink();
                return ValueListenableBuilder(
                  valueListenable: pageManager.playButtonNotifier,
                  builder: (context, state, _) {
                    final playing = state == ButtonState.playing;
                    return Container(
                      margin: const EdgeInsets.fromLTRB(
                        TarteelTokens.spaceLg,
                        0,
                        TarteelTokens.spaceLg,
                        TarteelTokens.spaceSm,
                      ),
                      padding: const EdgeInsets.all(TarteelTokens.spaceSm),
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.1),
                        borderRadius:
                            BorderRadius.circular(TarteelTokens.radiusSm),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.podcasts, color: colors.primary, size: 20),
                          const SizedBox(width: TarteelTokens.spaceXs),
                          Expanded(
                            child: Text(
                              playing
                                  ? 'شغّال الآن: ${station.name}'
                                  : 'متوقف: ${station.name}',
                              style: TextStyle(
                                fontFamily: TarteelTokens.bodyFontFamily,
                                fontSize: 13,
                                color: colors.onSurface,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: playing ? 'إيقاف' : 'تشغيل',
                            icon: Icon(
                              playing ? Icons.pause : Icons.play_arrow,
                              color: colors.primary,
                            ),
                            onPressed: () => playing
                                ? pageManager.pause()
                                : pageManager.play(),
                          ),
                          IconButton(
                            tooltip: 'إغلاق البث',
                            icon: Icon(Icons.stop, color: colors.outline),
                            onPressed: pageManager.stop,
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          Expanded(
            child: stations.isEmpty
                ? Center(
                    child: Text(
                      'مفيش إذاعة بالاسم ده',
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
                    itemCount: stations.length,
                    separatorBuilder: (_, __) => Divider(
                      color: colors.outline.withValues(alpha: 0.2),
                      height: 1,
                    ),
                    itemBuilder: (context, index) {
                      final station = stations[index];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.radio, color: colors.primary),
                        title: Text(
                          station.name,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 14,
                            color: colors.onSurface,
                          ),
                        ),
                        subtitle: Text(
                          'بث مباشر',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 11,
                            color: colors.outline,
                          ),
                        ),
                        trailing: Icon(Icons.play_circle_outline,
                            color: colors.outline),
                        onTap: pageManager == null
                            ? null
                            : () => _play(context, pageManager, station),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// الإذاعة اللي بتتسمع دلوقتي من معرّف عنصر التشغيل (`radio:<id>`).
  RadioStation? _stationForMediaId(String mediaId) {
    if (!mediaId.startsWith('radio:')) return null;
    final id = int.tryParse(mediaId.substring('radio:'.length));
    if (id == null) return null;
    for (final station in widget.stations) {
      if (station.id == id) return station;
    }
    return null;
  }

  List<RadioStation> _filtered() {
    final query = _query.trim();
    if (query.isEmpty) return widget.stations;
    return widget.stations
        .where((station) => station.name.contains(query))
        .toList();
  }

  Future<void> _play(BuildContext context, PageManager pageManager,
      RadioStation station) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await pageManager.playRadio(
          title: station.name, url: station.url, id: station.id);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('الإذاعة مش متاحة دلوقتي، جرّب إذاعة تانية',
              style: TextStyle(fontFamily: TarteelTokens.bodyFontFamily)),
        ),
      );
    }
  }
}

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:quran_fi/consts/radio_stations.dart';
import 'package:quran_fi/l10n/screens_b_ar.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/pages/screens_b/sb_common.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// الإذاعة — تصميم `radio_*` (٦ فريمات: ثيم ١ · ثيم ٢ · تحميل · فاضي · خطأ ·
/// نص طويل).
///
/// الشكل من الفريم: رأس بعنوان وسطر فرعي بيقول حالة الشاشة، وحاوية واحدة
/// (نصف قطر ١٦) فيها صفوف المحطات، وقرص تشغيل ٤٠dp في آخر كل صف.
///
/// **مساحة اللمس:** القرص ٤٠dp أصغر من ٤٨، فالهدف هو **الصف كله** (٦٢dp)
/// والقرص شكل بس (`IgnorePointer`) — القاعدة بتقول الصف يبقى الهدف لو الأيقونة
/// صغيرة، مش العكس.
///
/// البيانات من `radioStations` (مخزّنة مع التطبيق)، والتحميل قابل للحقن عشان
/// الحالات الأربعة تتختبر من غير شبكة.
class RadioScreenB extends StatefulWidget {
  const RadioScreenB({
    super.key,
    this.load,
    this.onPlay,
    this.onOtherStation,
    this.onBack,
    this.nowPlayingId,
  });

  /// مصدر المحطات. الافتراضي: القايمة المخزّنة مع التطبيق.
  final Future<List<RadioStation>> Function()? load;

  /// تشغيل محطة. لو null بنستخدم `PageManager` المسجّل، ولو مش مسجّل الصف
  /// بيظهر خامل بلون باهت (مش نص رمادي).
  final Future<void> Function(RadioStation station)? onPlay;

  /// «محطة أخرى» في حالة الخطأ — الوجهة مش شغل الشاشة.
  final VoidCallback? onOtherStation;

  final VoidCallback? onBack;

  /// معرّف المحطة الشغّالة دلوقتي (اختياري): صفها بيتلوّن.
  final int? nowPlayingId;

  @override
  State<RadioScreenB> createState() => _RadioScreenBState();
}

class _RadioScreenBState extends State<RadioScreenB>
    with SbLoadMixin<RadioScreenB, List<RadioStation>> {
  @override
  Future<List<RadioStation>> loadData() =>
      widget.load?.call() ?? Future<List<RadioStation>>.value(radioStations);

  @override
  bool isEmptyData(List<RadioStation> value) => value.isEmpty;

  Future<void> _play(RadioStation station) async {
    final Future<void> Function(RadioStation)? handler = widget.onPlay ??
        (GetIt.I.isRegistered<PageManager>()
            ? (RadioStation s) => GetIt.I<PageManager>().playRadio(
                  title: s.name,
                  url: s.url,
                  id: s.id,
                )
            : null);
    if (handler == null) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    try {
      await handler(station);
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            SbStrings.radioUnavailable,
            style: TextStyle(fontFamily: TarteelTokens.bodyFontFamily),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<RadioStation> stations = sbValue ?? const <RadioStation>[];
    return SbScreen(
      title: SbStrings.radioTitle,
      subtitle: switch (sbPhase) {
        SbPhase.loading => SbStrings.radioLoadingSubtitle,
        SbPhase.empty => SbStrings.radioEmptySubtitle,
        SbPhase.error => SbStrings.radioErrorSubtitle,
        SbPhase.ready => SbStrings.stationsLabel(stations.length),
      },
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      child: switch (sbPhase) {
        SbPhase.loading => const SbLoadingView(
            rows: 3,
            rowHeight: kSbStationRowHeight,
          ),
        SbPhase.error => SbErrorView(
            title: SbStrings.radioErrorTitle,
            hint: SbStrings.radioErrorHint,
            onRetry: () => setState(reload),
            secondary: SbGhostButton(
              label: SbStrings.radioOtherStation,
              onPressed: widget.onOtherStation ?? () => setState(reload),
            ),
          ),
        SbPhase.empty => SbEmptyView(
            icon: Icons.volume_up_outlined,
            title: SbStrings.radioEmptyTitle,
            hint: SbStrings.radioEmptyHint,
            action: SbPrimaryButton(
              label: SbStrings.retry,
              icon: Icons.refresh,
              onPressed: () => setState(reload),
            ),
          ),
        SbPhase.ready => _StationList(
            stations: stations,
            nowPlayingId: widget.nowPlayingId,
            onPlay: _play,
          ),
      },
    );
  }
}

class _StationList extends StatelessWidget {
  const _StationList({
    required this.stations,
    required this.nowPlayingId,
    required this.onPlay,
  });

  final List<RadioStation> stations;
  final int? nowPlayingId;
  final Future<void> Function(RadioStation station) onPlay;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceMd,
        TarteelTokens.spaceSm,
        TarteelTokens.spaceMd,
        TarteelTokens.spaceXl,
      ),
      children: <Widget>[
        SbGroup(
          children: <Widget>[
            for (final RadioStation station in stations)
              SbRow(
                key: ValueKey<String>('sb-radio-${station.id}'),
                title: station.name,
                subtitle: nowPlayingId == station.id
                    ? SbStrings.radioPlaying
                    : SbStrings.radioLive,
                minHeight: kSbStationRowHeight,
                highlighted: nowPlayingId == station.id,
                semanticLabel: '${SbStrings.radioPlay}: ${station.name}',
                onTap: () => onPlay(station),
                trailing: const IgnorePointer(child: SbPlayCircle()),
              ),
          ],
        ),
      ],
    );
  }
}

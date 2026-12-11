import 'dart:async';

import 'package:flutter/material.dart';
import 'package:quran_fi/components/hijri_banner.dart';
import 'package:quran_fi/services/adhan_scheduler.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/system_settings.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة مواقيت الصلاة والأذان (م٢).
///
/// المواقيت تُحسب على الجهاز بلا إنترنت من إحداثيات المدينة وطريقة الحساب
/// والمذهب، وكل صلاة لها مفتاح تنبيه بصوت من نغمات التطبيق المولّدة.
class PrayerTimesPage extends StatefulWidget {
  const PrayerTimesPage({super.key, this.settings, this.scheduler, this.now});

  final PrayerSettings? settings;
  final AdhanScheduler? scheduler;
  final DateTime? now;

  @override
  State<PrayerTimesPage> createState() => _PrayerTimesPageState();
}

class _PrayerTimesPageState extends State<PrayerTimesPage> {
  late final PrayerSettings _settings = widget.settings ?? getIt<PrayerSettings>();
  late final AdhanScheduler? _scheduler =
      widget.scheduler ?? (getIt.isRegistered<AdhanScheduler>() ? getIt<AdhanScheduler>() : null);
  bool _ready = false;

  /// R3-٤: مؤقّت بيحرّك العدّاد التنازلي كل ثانية.
  Timer? _ticker;
  String? _deviceZone;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _init();
    if (widget.now == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    _readDeviceZone();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// R3-٥: المواقيت محسوبة لمصر. لو توقيت الجهاز مختلف، بنقولها صريحة بدل
  /// ما نعرض وقت مش بتوقيت المستخدم.
  Future<void> _readDeviceZone() async {
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      if (mounted) setState(() => _deviceZone = zone.identifier);
    } catch (_) {
      // مفيش معلومات توقيت: مفيش تحذير.
    }
  }

  Future<void> _init() async {
    await _settings.load();
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _sync() async {
    await _scheduler?.sync(now: _now);
    if (mounted) setState(() {});
  }

  Future<void> _toggle(PrayerName name, bool value) async {
    // R3-٣: أول ما المستخدم يفعّل أذان، لازم نطلب إذن الإشعارات. قبل كده
    // كان بيتفعّل والإشعارات مرفوضة، فما بيوصلهوش حاجة وهو فاكر إنه مفعّل.
    if (value) {
      final gateway =
          getIt.isRegistered<NotificationGateway>() ? getIt<NotificationGateway>() : null;
      final granted = await gateway?.requestPermission() ?? true;
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('من غير إذن الإشعارات الأذان مش هيوصلك'),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'افتح الإعدادات',
            onPressed: () => const SystemSettings().openNotificationSettings(),
          ),
        ));
      }
    }
    await _settings.setEnabled(name, value);
    await _sync();
  }

  Future<void> _pickFromList<T>({
    required String title,
    required List<T> values,
    required String Function(T) label,
    required T selected,
    required Future<void> Function(T) onPick,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(title),
        children: [
          for (final value in values)
            SimpleDialogOption(
              onPressed: () async {
                await onPick(value);
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              },
              child: Row(
                children: [
                  Expanded(child: Text(label(value))),
                  if (value == selected)
                    Icon(Icons.check,
                        color: Theme.of(dialogContext).colorScheme.primary),
                ],
              ),
            ),
        ],
      ),
    );
    await _sync();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final times = _settings.today(_now);
    final next = PrayerCalculator.nextPrayer(
      city: _settings.city,
      now: _now,
      method: _settings.method,
      madhab: _settings.madhab,
    );
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: AppBar(title: const Text('مواقيت الصلاة')),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                TarteelTokens.spaceLg,
                TarteelTokens.spaceMd,
                TarteelTokens.spaceLg,
                TarteelTokens.spaceXl,
              ),
              children: [
                // التاريخ الهجري (طلب أحمد، ١٠ ديسمبر ٢٠٢٦).
                HijriBanner(date: _now),
                const SizedBox(height: TarteelTokens.spaceSm),
                if (next != null)
                  Container(
                    padding: const EdgeInsets.all(TarteelTokens.spaceMd),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(
                        colors.primary.withValues(alpha: 0.12),
                        colors.surface,
                      ),
                      borderRadius:
                          BorderRadius.circular(TarteelTokens.radiusMd),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'الصلاة الجاية: ${next.name.arabic}',
                          style: TextStyle(
                            fontFamily: TarteelTokens.headingFontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${PrayerCalculator.label(next.at)} · ${_settings.city.nameAr}',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            color: colors.outline,
                          ),
                        ),
                        const SizedBox(height: 2),
                        // R3-٤: العدّاد التنازلي للصلاة الجاية.
                        Text(
                          'باقي ${countdownLabel(next.at.difference(_now))}',
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (_deviceZone != null && !_deviceZone!.contains('Cairo'))
                  Padding(
                    padding: const EdgeInsets.only(top: TarteelTokens.spaceSm),
                    child: Text(
                      'توقيت جهازك ($_deviceZone) مش توقيت مصر. المواقيت محسوبة '
                      'لمدينة ${_settings.city.nameAr} بتوقيت مصر.',
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 12,
                        height: 1.5,
                        color: colors.outline,
                      ),
                    ),
                  ),
                const SizedBox(height: TarteelTokens.spaceMd),
                for (final name in PrayerName.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      name.arabic,
                      style: TextStyle(
                        fontFamily: TarteelTokens.headingFontFamily,
                        fontSize: 16,
                        color: colors.onSurface,
                      ),
                    ),
                    subtitle: Text(
                      PrayerCalculator.label(times[name]!),
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontSize: 13,
                        color: colors.outline,
                      ),
                    ),
                    trailing: Switch(
                      value: _settings.enabled.contains(name),
                      onChanged: (value) => _toggle(name, value),
                    ),
                  ),
                const Divider(height: TarteelTokens.spaceLg),
                _SettingRow(
                  label: 'المدينة',
                  value: _settings.city.nameAr,
                  onTap: () => _pickFromList<PrayerCity>(
                    title: 'المدينة',
                    values: PrayerCity.presets,
                    label: (city) => city.nameAr,
                    selected: _settings.city,
                    onPick: _settings.setCity,
                  ),
                ),
                _SettingRow(
                  label: 'طريقة الحساب',
                  value: _settings.method.arabic,
                  onTap: () => _pickFromList<PrayerMethod>(
                    title: 'طريقة الحساب',
                    values: PrayerMethod.values,
                    label: (method) => method.arabic,
                    selected: _settings.method,
                    onPick: _settings.setMethod,
                  ),
                ),
                _SettingRow(
                  label: 'وقت العصر',
                  value: _settings.madhab.arabic,
                  onTap: () => _pickFromList<AsrMadhab>(
                    title: 'وقت العصر',
                    values: AsrMadhab.values,
                    label: (madhab) => madhab.arabic,
                    selected: _settings.madhab,
                    onPick: _settings.setMadhab,
                  ),
                ),
                const SizedBox(height: TarteelTokens.spaceMd),
                Text(
                  'صوت التنبيه',
                  style: TextStyle(
                    fontFamily: TarteelTokens.headingFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: TarteelTokens.spaceXs),
                Wrap(
                  spacing: TarteelTokens.spaceXs,
                  children: [
                    for (final sound in PrayerSound.values)
                      ChoiceChip(
                        label: Text(sound.arabic),
                        selected: _settings.sound == sound,
                        onSelected: (_) async {
                          await _settings.setSound(sound);
                          await _sync();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: TarteelTokens.spaceMd),
                Text(
                  'المواقيت تُحسب على الجهاز بلا إنترنت. نغمات التنبيه مولّدة '
                  'داخل التطبيق، ومفيش أي صوت مسجّل من مصدر خارجي.',
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 12,
                    height: 1.5,
                    color: colors.outline,
                  ),
                ),
              ],
            ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 14,
          color: colors.onSurface,
        ),
      ),
      subtitle: Text(
        value,
        style: TextStyle(
          fontFamily: TarteelTokens.bodyFontFamily,
          fontSize: 13,
          color: colors.outline,
        ),
      ),
      trailing: Icon(Icons.chevron_left, color: colors.outline),
      onTap: onTap,
    );
  }
}

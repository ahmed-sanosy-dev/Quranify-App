import 'dart:async';

import 'package:flutter/material.dart';
import 'package:quran_fi/services/adhan_permission_notice.dart';
import 'package:quran_fi/services/notification_permission.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/prayer_times.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطر «الأذان مش هيرنّ في وقته» **جوّه تخطيط الرئيسية**، مش فوقها.
///
/// ١٧ ديسمبر ٢٠٢٦: كان `SnackBar` من `main.dart`، فطلع على ثيم «ليلة المحراب»
/// بخلفية كريمي (`#EDE6D8` — دور `inverseSurface` الافتراضي، مش من اللوحة)،
/// ونص الزرار `#9BB0AA` عليها بتباين **١٫٨٤:١**، وواقف فوق المحتوى بيغطيه.
///
/// دلوقتي: كارت في التخطيط بيدفع المحتوى لتحت، وألوانه كلها من أدوار اللوحة
/// المعرَّفة في `buildTarteelTheme` (`secondary` = سطح اللوحة المرتفع،
/// `onSurface` = نص اللوحة، `primary` = الأكسنت)، فبيتبدّل مع الثيم الأربعة.
///
/// القياس على اللقطة (نفس المعادلة `(L1+0.05)/(L2+0.05)`):
/// نص/خلفية ١٣٫٥٤ · زرار/خلفية ٩٫٢١ على «ليلة المحراب»، وكلها ≥ ٤٫٥ في الأربعة.
///
/// بيفضل ظاهر طول ما الحالة قايمة (الأذان مفعّل والإذن مرفوض)، وبيختفي:
/// - أول ما الإذن يتمنح (إعادة فحص عند الرجوع للتطبيق)،
/// - أو لما المستخدم يقفله (بيتسجّل «شافه» فما بيرجعش غير لما يلمس إعداد الأذان).
class AdhanExactBanner extends StatefulWidget {
  const AdhanExactBanner({
    super.key,
    this.gateway,
    this.settings,
    this.message,
  });

  /// نص الكارت. الافتراضي هو نص الحالة الحقيقي؛ الاختبارات بتثبّت الجولدن
  /// بنص ثابت عشان تغيير الكوبي ما يكسرش صورة التصميم.
  final String? message;

  /// نفس فكرة `HijriBanner.debugToday`: قيم ثابتة للاختبارات بس، عشان
  /// الجولدن يختبر تصميم الكارت مش الكوبي.
  static String? debugMessageOverride;

  /// للحقن في الاختبارات. في التطبيق بيتقرا من الـlocator.
  final NotificationGateway? gateway;
  final PrayerSettings? settings;

  @override
  State<AdhanExactBanner> createState() => _AdhanExactBannerState();
}

class _AdhanExactBannerState extends State<AdhanExactBanner>
    with WidgetsBindingObserver {
  bool _visible = false;

  NotificationGateway? get _gateway =>
      widget.gateway ??
      (getIt.isRegistered<NotificationGateway>()
          ? getIt<NotificationGateway>()
          : null);

  PrayerSettings? get _settings =>
      widget.settings ??
      (getIt.isRegistered<PrayerSettings>() ? getIt<PrayerSettings>() : null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // المستخدم راح إعدادات النظام وسمح: السطر يختفي لوحده لما يرجع.
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final settings = _settings;
    if (settings == null) return;
    bool next;
    try {
      next = await AdhanPermissionNotice.shouldShow(
        settings: settings,
        gateway: _gateway,
      );
      // ١٧ ديسمبر ٢٠٢٦: أولوية العرض. لو إذن الإشعارات نفسه مقفول،
      // `NotificationPermissionBanner` بيظهر وهو الأهم (من غيره مفيش أي
      // إشعار أصلًا). مش هنكدّس تحذيرين فوق بعض على أول تشغيل.
      if (next) {
        final notifications = await readNotificationPermission(_gateway);
        if (notifications == NotificationPermissionState.denied) next = false;
      }
    } catch (_) {
      next = false;
    }
    if (!mounted || next == _visible) return;
    setState(() => _visible = next);
  }

  Future<void> _dismiss() async {
    if (mounted) setState(() => _visible = false);
    await AdhanPermissionNotice.markSeen();
  }

  Future<void> _allow() async {
    final granted = await _gateway?.requestExactAlarmsPermission() ?? false;
    if (!mounted) return;
    if (granted) {
      setState(() => _visible = false);
    } else {
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceMd,
        TarteelTokens.spaceSm,
        TarteelTokens.spaceMd,
        0,
      ),
      padding: const EdgeInsetsDirectional.fromSTEB(
        TarteelTokens.spaceSm,
        TarteelTokens.spaceXs,
        TarteelTokens.spaceXs,
        TarteelTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: colors.secondary,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
        border: Border.all(color: colors.outlineVariant),
      ),
      // سطرين: العنوان + الإغلاق فوق، والزرار تحت. سطر واحد بيفيض ١٨px
      // عند ٣٩٠dp (نفس عيب صف المشغّل) لأن نص الزرار طويل.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(Icons.alarm_off_outlined, size: 18, color: colors.primary),
              const SizedBox(width: TarteelTokens.spaceXs),
              Expanded(
                child: Text(
                  widget.message ??
                      AdhanExactBanner.debugMessageOverride ??
                      AdhanPermissionNotice.line,
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontSize: 12,
                    height: 1.5,
                    color: colors.onSurface,
                  ),
                ),
              ),
              IconButton(
                onPressed: _dismiss,
                icon: const Icon(Icons.close, size: 18),
                color: colors.onSurface,
                tooltip: 'إغلاق',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: _allow,
              style: TextButton.styleFrom(
                foregroundColor: colors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: TarteelTokens.spaceXs,
                ),
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                AdhanPermissionNotice.action,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

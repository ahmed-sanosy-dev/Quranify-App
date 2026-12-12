import 'package:flutter/material.dart';
import 'package:quran_fi/services/notification_permission.dart';
import 'package:quran_fi/services/notifications/notification_gateway.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/system_settings.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// سطر واحد في الرئيسية لما إذن الإشعارات يبقى مقفول.
///
/// سطر وزرار، من غير مودال ولا حاجة توقف الاستخدام: الهدف إن المستخدم يعرف
/// ليه مفيش إشعارات، مش إننا نقفله. بيعيد الفحص لما يرجع للتطبيق من إعدادات
/// النظام، فيختفي أول ما الإذن يتفتح.
class NotificationPermissionBanner extends StatefulWidget {
  const NotificationPermissionBanner({super.key, this.gateway});

  final NotificationGateway? gateway;

  @override
  State<NotificationPermissionBanner> createState() =>
      _NotificationPermissionBannerState();
}

class _NotificationPermissionBannerState
    extends State<NotificationPermissionBanner> with WidgetsBindingObserver {
  NotificationPermissionState _state = NotificationPermissionState.unknown;

  NotificationGateway? get _gateway =>
      widget.gateway ??
      (getIt.isRegistered<NotificationGateway>()
          ? getIt<NotificationGateway>()
          : null);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final next = await readNotificationPermission(_gateway);
    if (!mounted || next == _state) return;
    setState(() => _state = next);
  }

  @override
  Widget build(BuildContext context) {
    final text = notificationBannerText(_state);
    if (text == null) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        TarteelTokens.spaceMd,
        TarteelTokens.spaceSm,
        TarteelTokens.spaceMd,
        0,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: TarteelTokens.spaceSm,
        vertical: TarteelTokens.spaceXs,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.notifications_off_outlined,
              size: 18, color: colors.outline),
          const SizedBox(width: TarteelTokens.spaceXs),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                color: colors.onSurface,
              ),
            ),
          ),
          TextButton(
            onPressed: () => const SystemSettings().openNotificationSettings(),
            child: const Text('افتح الإعدادات'),
          ),
        ],
      ),
    );
  }
}

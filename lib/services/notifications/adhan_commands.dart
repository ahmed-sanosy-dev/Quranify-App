import 'dart:async';
import 'dart:isolate' show ReceivePort;
import 'dart:ui' show IsolateNameServer;

/// اسم البورت اللي بيستقبل أوامر أزرار إشعار الأذان.
const String kAdhanCommandsPort = 'tarteel/adhan_commands';

/// أوامر أزرار إشعار الأذان.
enum AdhanCommand { stop, mute }

/// معرّفات الأزرار زي ما بتتبعت في `actionId`.
const String kAdhanActionStop = 'stop';
const String kAdhanActionMute = 'mute';

/// يحوّل `actionId` لأمر، ويرجّع null لأي حاجة تانية.
AdhanCommand? adhanCommandFromActionId(String? actionId) => switch (actionId) {
      kAdhanActionStop => AdhanCommand.stop,
      kAdhanActionMute => AdhanCommand.mute,
      _ => null,
    };

/// بورت أوامر الأذان في الـmain isolate.
///
/// أزرار الإشعار بتتنفّذ في background isolate، وخدمة الصوت عايشة في الـmain
/// isolate، فبنمرّر الأمر عبر `IsolateNameServer` بدل `MethodChannel` (اللي
/// بيروح للمنصة مش للـmain). البورت بيتسجّل وقت ما الأذان شغال بس، فلو الخدمة
/// مش شغالة الأمر بيبقى no-op آمن.
class AdhanCommandChannel {
  AdhanCommandChannel({this.timeout = const Duration(seconds: 2)});

  /// سقف زمني للاستجابة: لو الخدمة ما ردّتش، بنعتبره no-op بدل ما نعلّق.
  final Duration timeout;

  ReceivePort? _port;
  StreamSubscription<Object?>? _sub;

  /// هل البورت متسجّل دلوقتي؟ (للاختبار والحالة)
  bool get isListening => _port != null;

  /// يفتح البورت ويوصّل الأوامر بـ[onCommand].
  void start(void Function(AdhanCommand command) onCommand) {
    stop();
    final port = ReceivePort();
    _port = port;
    IsolateNameServer.registerPortWithName(port.sendPort, kAdhanCommandsPort);
    _sub = port.listen((message) {
      final command =
          adhanCommandFromActionId(message is String ? message : null);
      if (command == null) return;
      onCommand(command);
    });
  }

  /// يقفل البورت ويمسح تسجيله. لازم يتنادى في `finally` بعد الأذان.
  void stop() {
    _sub?.cancel();
    _sub = null;
    final port = _port;
    if (port != null) {
      IsolateNameServer.removePortNameMapping(kAdhanCommandsPort);
      port.close();
    }
    _port = null;
  }

  /// ينفّذ أمر جاي من إشعار مع سقف زمني، ويرجّع false لو ما فيش استجابة.
  static Future<bool> runWithTimeout(
    Future<void> Function() action, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    try {
      await Future.any(<Future<void>>[
        action(),
        Future<void>.delayed(timeout),
      ]);
      return true;
    } catch (_) {
      return false;
    }
  }
}

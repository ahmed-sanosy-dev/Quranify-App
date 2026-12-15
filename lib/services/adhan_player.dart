import 'dart:async';

import 'package:flutter/services.dart';

/// عميل رفيع لخدمة الأذان الأصلية (`AdhanPlaybackService` في Kotlin).
///
/// **الخدمة هي المصدر الوحيد لصوت الأذان.** مفيش مشغّل تاني في Dart: مسارين
/// بيشغّلوا نفس الملف = صوتين وحالة مزدوجة. الشاشة بتعرض حالة الخدمة
/// وتتحكم فيها من هنا.
class AdhanPlayer {
  AdhanPlayer({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'tarteel/adhan_playback';

  final MethodChannel _channel;

  String? _resource;
  bool _muted = false;

  /// آخر صوت اتطلب تشغيله (null = مفيش تشغيل من التطبيق).
  String? get resource => _resource;
  bool get isMuted => _muted;

  /// يبدأ تشغيل الأذان في الخدمة.
  Future<void> start(String rawResource) async {
    await _channel.invokeMethod<bool>('start', <String, Object?>{
      'resource': rawResource,
    });
    _resource = rawResource;
    _muted = false;
  }

  /// كتم: الخدمة بتوطّي الصوت لصفر والتشغيل شغال.
  Future<void> mute() async {
    await _channel.invokeMethod<bool>('mute');
    _muted = true;
  }

  /// إيقاف كامل: الصوت يقف والإشعار بيتشال.
  Future<void> stop() async {
    await _channel.invokeMethod<bool>('stop');
    _resource = null;
    _muted = false;
  }
}

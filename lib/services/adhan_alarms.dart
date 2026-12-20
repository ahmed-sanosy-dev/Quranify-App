import 'package:flutter/services.dart';

/// عميل جدولة منبّهات الأذان (`AdhanAlarms` + `AlarmManager` في Kotlin).
///
/// المنبّه بيشتغل والتطبيق مقفول: `AlarmManager` بيصحّي `AdhanAlarmReceiver`
/// اللي بيبدأ خدمة تشغيل الأذان. لو إذن المنبّهات الدقيقة مرفوض، الجدولة بتنزل
/// لمنبّه غير دقيق زي الإشعارات المجدولة بالظبط.
class AdhanAlarms {
  AdhanAlarms({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'tarteel/adhan_alarm';

  final MethodChannel _channel;

  /// هل المنبّهات الدقيقة مسموحة؟ (أندرويد ١٢+، وtrue على الأقدم)
  Future<bool> canScheduleExact() async {
    final allowed = await _channel.invokeMethod<bool>('canScheduleExact');
    return allowed ?? true;
  }

  /// يجدول منبّهًا لصلاة واحدة. [id] معرّف ثابت لكل صلاة/يوم عشان الإلغاء.
  ///
  /// بيرجّع `false` لو إذن المنبّهات الدقيقة مرفوض: ساعتها مفيش منبّه خالص،
  /// لأن البديل الغير دقيق معناه أذان في وقت غلط والمستخدم فاكره في وقته.
  Future<bool> schedule({
    required int id,
    required DateTime at,
    required String rawResource,
    required String prayer,
    String? recording,
  }) async {
    final scheduled =
        await _channel.invokeMethod<bool>('schedule', <String, Object?>{
      'id': id,
      'atMillis': at.millisecondsSinceEpoch,
      'resource': rawResource,
      // اسم الصلاة بيوصل مع المنبّه لحد الإشعار: إشعار من غير اسم صلاة
      // مش عارف هو بيأذّن لأي صلاة (١٦ ديسمبر ٢٠٢٦).
      'prayer': prayer,
      // اسم التسجيل بيتعرض في الكارت المفصّل («تسجيل الحرم المكي»).
      if (recording != null) 'recording': recording,
    });
    return scheduled ?? false;
  }

  /// يجدول منبّهًا **غير دقيق** لنفس الصلاة — البديل لما إذن المنبّهات
  /// الدقيقة مرفوض.
  ///
  /// قرار ٢٠ ديسمبر ٢٠٢٦: الأذان يفضل شغال بمؤقت غير دقيق (يتأخر دقايق)
  /// بدل ما يقف، والواجهة تقول للمستخدم في سطر واحد. الرفض مش خطأ.
  Future<bool> scheduleInexact({
    required int id,
    required DateTime at,
    required String rawResource,
    required String prayer,
    String? recording,
  }) async {
    final scheduled = await _channel
        .invokeMethod<bool>('scheduleInexact', <String, Object?>{
      'id': id,
      'atMillis': at.millisecondsSinceEpoch,
      'resource': rawResource,
      'prayer': prayer,
      if (recording != null) 'recording': recording,
    });
    return scheduled ?? false;
  }

  /// يلغي كل منبّهات الأذان الممكنة (٣١ يوم × ٥ صلوات). بيتنادى لما إذن
  /// المنبّهات الدقيقة يترفض، عشان ما يفضلش منبّه من تشغيل سابق مسجّل.
  Future<void> cancelAll() async {
    await _channel.invokeMethod<bool>('cancelAll');
  }

  Future<void> cancel(int id) async {
    await _channel.invokeMethod<bool>('cancel', <String, Object?>{'id': id});
  }
}

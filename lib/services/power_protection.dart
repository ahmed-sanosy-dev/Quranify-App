import 'package:flutter/services.dart';

/// حالة حماية الأذان من قتل التطبيقات في الخلفية.
class PowerProtectionState {
  const PowerProtectionState({
    required this.ignoringBatteryOptimizations,
    required this.manufacturer,
  });

  /// هل التطبيق مستثنى من تحسين البطارية؟
  final bool ignoringBatteryOptimizations;

  /// اسم الشركة المصنّعة (بتظهر في نص فتح شاشة التشغيل التلقائي).
  final String manufacturer;

  static const PowerProtectionState unknown = PowerProtectionState(
    ignoringBatteryOptimizations: true,
    manufacturer: '',
  );
}

/// عميل حماية الطاقة (`PowerProtection` في Kotlin).
///
/// أندرويد الصيني (شاومي · أوبو · فيفو · هواوي · سامسونج) عنده مدير طاقة بيقتل
/// التطبيقات ويقطع المنبّهات. مفيش API موحّد، فبنقرا حالة استثناء البطارية
/// ونطلبها، وبنفتح شاشة «التشغيل التلقائي» بتاعة الشركة لو موجودة.
class PowerProtectionClient {
  PowerProtectionClient({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'tarteel/power';

  final MethodChannel _channel;

  Future<PowerProtectionState> state() async {
    final result = await _channel.invokeMapMethod<String, Object?>('state');
    if (result == null) return PowerProtectionState.unknown;
    return PowerProtectionState(
      ignoringBatteryOptimizations:
          result['ignoringBatteryOptimizations'] as bool? ?? true,
      manufacturer: (result['manufacturer'] as String? ?? '').trim(),
    );
  }

  /// يفتح طلب استثناء البطارية. بيرجّع true لو شاشة اتفتحت.
  Future<bool> requestBatteryExemption() async =>
      await _channel.invokeMethod<bool>('requestBatteryExemption') ?? false;

  /// يفتح شاشة التشغيل التلقائي للشركة، أو إعدادات التطبيق لو مش موجودة.
  Future<bool> openAutostart() async =>
      await _channel.invokeMethod<bool>('openAutostart') ?? false;
}

/// نص سطر حماية الأذان — بلا أي وعد مش مضمون.
///
/// لو الاستثناء ممنوح: «مفعّل». لو مش ممنوح: بنقول الحقيقة اللي بنعرفها
/// («ممكن يتقطع») ونعرض الفعل، مش نوعد بوصول مضمون.
String batteryProtectionLabel(bool? ignoring) => switch (ignoring) {
      // ما قدرناش نقرا الحالة ⇒ ما بنقولش «مفعّل» ولا «مقفول» من غير دليل.
      null => 'اضغط للفحص',
      true => 'مفعّل',
      false => 'الأذان ممكن يتقطع — اضغط للتفعيل',
    };

/// نص سطر التشغيل التلقائي باسم الشركة.
String autostartLabel(String manufacturer) {
  final name = manufacturer.trim();
  if (name.isEmpty) return 'افتح إعدادات التشغيل التلقائي';
  return 'افتح إعدادات التشغيل التلقائي ($name)';
}

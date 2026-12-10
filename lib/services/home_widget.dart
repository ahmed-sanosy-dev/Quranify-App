import 'package:flutter/services.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/quran_repository.dart';

/// محتوى الودجت كما سيظهر على شاشة الهوم.
class HomeWidgetPayload {
  const HomeWidgetPayload({
    required this.title,
    required this.body,
    required this.footer,
  });

  final String title;
  final String body;
  final String footer;

  Map<String, String> toMap() => <String, String>{
        'title': title,
        'body': body,
        'footer': footer,
      };

  @override
  bool operator ==(Object other) =>
      other is HomeWidgetPayload &&
      other.title == title &&
      other.body == body &&
      other.footer == footer;

  @override
  int get hashCode => Object.hash(title, body, footer);

  @override
  String toString() => 'HomeWidgetPayload($title | $body | $footer)';
}

/// آية اليوم: اختيار ثابت لنفس اليوم، ومختلف من يوم ليوم.
///
/// لا عشوائية: نفس التاريخ يعطي نفس الآية على كل جهاز، فالودجت لا يتغيّر
/// عند كل تحديث. الاختيار على عدد أيام منذ ١ يناير ١٩٧٠ مقسومًا على عدد الآيات.
class DailyVerse {
  const DailyVerse._();

  static QuranVerse pick(QuranMushaf mushaf, DateTime date) {
    final day = DateTime.utc(date.year, date.month, date.day)
            .millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    final index = day % mushaf.verseCount;
    return mushaf.verses[index];
  }

  /// محتوى الودجت لآية اليوم.
  static HomeWidgetPayload payloadFor(QuranMushaf mushaf, DateTime date) {
    final verse = pick(mushaf, date);
    final surah = mushaf.surah(verse.surah);
    final name = surah?.name ?? '';
    return HomeWidgetPayload(
      title: 'آية اليوم',
      body: verse.uthmani,
      footer: '$name · آية ${arabicDigits(verse.ayah)}',
    );
  }
}

/// جسر الودجت مع الشغل الأصلي على أندرويد.
///
/// لا شيء يحدث على المنصات التي لا ودجت فيها (الويب والاختبارات): الاستدعاء
/// يرجع false بدل أن يرمي، فالواجهة تتصرف بهدوء.
class HomeWidgetBridge {
  const HomeWidgetBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'tarteel/widget';

  final MethodChannel _channel;

  Future<bool> update(HomeWidgetPayload payload) async {
    try {
      await _channel.invokeMethod<void>('update', payload.toMap());
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> isSupported() async {
    try {
      final supported = await _channel.invokeMethod<bool>('isSupported');
      return supported ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

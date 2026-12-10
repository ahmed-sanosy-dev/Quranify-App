// ignore_for_file: deprecated_member_use
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// نوع التذكير: واحد من تذكيرات ترتيل الجاهزة، أو تذكير كتبه المستخدم بنفسه.
enum ReminderKind { wird, morningAzkar, eveningAzkar, khatma, fridayKahf, custom }

/// تذكير واحد: نص ووقت وأيام تكرار.
///
/// ت٦ (طلب أحمد، ١٠ ديسمبر ٢٠٢٦): «إشعارات تلقائية في أوقات مختلفة من اليوم
/// + إشعارات يضيفها المستخدم بنفسه». التذكير الوحيد اللي كان موجود هو تذكير
/// الورد في `ReminderSettings`، وده بيبني فوقه بدل ما يلغيه.
class ReminderItem {
  ReminderItem({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.hour,
    required this.minute,
    this.enabled = false,
    Set<int>? weekdays,
  }) : weekdays = weekdays ?? <int>{};

  final String id;
  final ReminderKind kind;
  String title;
  String body;
  int hour;
  int minute;
  bool enabled;

  /// أيام التكرار: ١ = الاثنين … ٧ = الأحد. فاضية = كل يوم.
  final Set<int> weekdays;

  bool get isCustom => kind == ReminderKind.custom;

  /// هل اليوم داخل أيام التكرار؟
  bool repeatsOn(int weekday) => weekdays.isEmpty || weekdays.contains(weekday);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'kind': kind.name,
        'title': title,
        'body': body,
        'hour': hour,
        'minute': minute,
        'enabled': enabled,
        'weekdays': weekdays.toList()..sort(),
      };

  static ReminderItem? fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String) return null;
    final kind = ReminderKind.values.firstWhere(
      (k) => k.name == json['kind'],
      orElse: () => ReminderKind.custom,
    );
    return ReminderItem(
      id: id,
      kind: kind,
      title: (json['title'] as String?) ?? '',
      body: (json['body'] as String?) ?? '',
      hour: (json['hour'] as int?) ?? 20,
      minute: (json['minute'] as int?) ?? 0,
      enabled: (json['enabled'] as bool?) ?? false,
      weekdays: <int>{
        for (final day in (json['weekdays'] as List<dynamic>? ?? const []))
          (day as num).toInt(),
      },
    );
  }
}

/// خطة التذكيرات: التذكيرات الجاهزة + اللي المستخدم ضافه، محفوظة محليًا.
class ReminderPlan extends ChangeNotifier {
  ReminderPlan({Future<SharedPreferences> Function()? prefs})
      : _prefs = prefs ?? SharedPreferences.getInstance;

  static const String prefsKey = 'reminderPlan';

  final Future<SharedPreferences> Function() _prefs;
  final List<ReminderItem> _items = <ReminderItem>[];

  List<ReminderItem> get items => List<ReminderItem>.unmodifiable(_items);

  List<ReminderItem> get enabledItems =>
      _items.where((item) => item.enabled).toList();

  List<ReminderItem> get customItems =>
      _items.where((item) => item.isCustom).toList();

  ReminderItem? byId(String id) {
    for (final item in _items) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// التذكيرات الجاهزة اللي بيبدأ بيها التطبيق.
  static List<ReminderItem> defaults() => <ReminderItem>[
        ReminderItem(
          id: 'wird',
          kind: ReminderKind.wird,
          title: 'ورد القرآن',
          body: 'وقت وردك اليومي. افتح ترتيل واقرأ صفحتك.',
          hour: 20,
          minute: 0,
        ),
        ReminderItem(
          id: 'morning',
          kind: ReminderKind.morningAzkar,
          title: 'أذكار الصباح',
          body: 'ابدأ يومك بأذكار الصباح.',
          hour: 6,
          minute: 30,
        ),
        ReminderItem(
          id: 'evening',
          kind: ReminderKind.eveningAzkar,
          title: 'أذكار المساء',
          body: 'وقت أذكار المساء.',
          hour: 18,
          minute: 30,
        ),
        ReminderItem(
          id: 'khatma',
          kind: ReminderKind.khatma,
          title: 'ورد الختمة',
          body: 'لسه صفحتك النهاردة مستنية.',
          hour: 21,
          minute: 0,
        ),
        ReminderItem(
          id: 'friday_kahf',
          kind: ReminderKind.fridayKahf,
          title: 'سورة الكهف',
          body: 'يوم الجمعة: اقرأ سورة الكهف.',
          hour: 9,
          minute: 0,
          weekdays: <int>{5}, // الجمعة
        ),
      ];

  Future<void> load() async {
    final prefs = await _prefs();
    final raw = prefs.getStringList(prefsKey);
    _items.clear();
    if (raw == null || raw.isEmpty) {
      _items.addAll(defaults());
    } else {
      for (final entry in raw) {
        try {
          final item =
              ReminderItem.fromJson(jsonDecode(entry) as Map<String, dynamic>);
          if (item != null) _items.add(item);
        } catch (_) {
          // صف تالف ما يمنعش فتح الشاشة.
        }
      }
      // أي تذكير جاهز جديد (نسخة أحدث من التطبيق) يتضاف بلا ما نمسح الموجود.
      for (final item in defaults()) {
        if (byId(item.id) == null) _items.add(item);
      }
    }
    notifyListeners();
    await _save();
  }

  Future<void> toggle(String id, bool enabled) async {
    final item = byId(id);
    if (item == null) return;
    item.enabled = enabled;
    notifyListeners();
    await _save();
  }

  Future<void> setTime(String id, {required int hour, required int minute}) async {
    final item = byId(id);
    if (item == null) return;
    item
      ..hour = hour
      ..minute = minute;
    notifyListeners();
    await _save();
  }

  /// تذكير يكتبه المستخدم بنفسه. بيرجع false لو النص فاضي.
  Future<bool> addCustom({
    required String title,
    String body = '',
    required int hour,
    required int minute,
    Set<int> weekdays = const <int>{},
  }) async {
    final text = title.trim();
    if (text.isEmpty) return false;
    final item = ReminderItem(
      id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
      kind: ReminderKind.custom,
      title: text,
      body: body.trim(),
      hour: hour,
      minute: minute,
      enabled: true,
      weekdays: weekdays,
    );
    _items.add(item);
    notifyListeners();
    await _save();
    return true;
  }

  /// حذف تذكير المستخدم. التذكيرات الجاهزة ما بتتحذفش، بتتقفل بس.
  Future<void> remove(String id) async {
    final item = byId(id);
    if (item == null || !item.isCustom) return;
    _items.remove(item);
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final prefs = await _prefs();
    await prefs.setStringList(
      prefsKey,
      _items.map((item) => jsonEncode(item.toJson())).toList(),
    );
  }
}

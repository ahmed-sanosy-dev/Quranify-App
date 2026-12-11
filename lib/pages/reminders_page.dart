import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/services/reminder_plan.dart';
import 'package:quran_fi/services/reminder_planner.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/services/system_settings.dart';

/// شاشة تذكيرات المواعيد (ت٦).
///
/// تعرض التذكيرات الجاهزة (ورد، أذكار صباح ومساء، ختمة، الكهف يوم الجمعة) مع
/// مفتاح تشغيل ووقت يختاره المستخدم، وتسمح بإضافة تذكيرات يكتبها بنفسه بأيام
/// تكرار، وحذف تذكيرات المستخدم فقط. التذكيرات الجاهزة تُقفل ولا تُحذف.
class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key});

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  final plan = getIt<ReminderPlan>();
  final planner = getIt<ReminderPlanner>();
  bool _loaded = false;

  static const List<String> _weekdayNames = <String>[
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await plan.load();
    if (mounted) setState(() => _loaded = true);
  }

  String timeLabel(ReminderItem item) {
    final isPm = item.hour >= 12;
    final h12 = item.hour % 12 == 0 ? 12 : item.hour % 12;
    final mm = item.minute.toString().padLeft(2, '0');
    return '${arabicDigits(h12)}:${arabicDigits(mm)} ${isPm ? 'م' : 'ص'}';
  }

  String daysLabel(ReminderItem item) {
    // المناسبات الهجرية مش بأيام أسبوع، فنعرض موعدها الهجري.
    switch (item.kind) {
      case ReminderKind.whiteDays:
        return '١٣ و١٤ و١٥ من كل شهر هجري';
      case ReminderKind.ramadan:
        return '١ رمضان';
      case ReminderKind.ashura:
        return '١٠ محرم';
      default:
        break;
    }
    if (item.weekdays.isEmpty) return 'كل يوم';
    final names = item.weekdays.toList()..sort();
    return names.map((day) => _weekdayNames[day - 1]).join('، ');
  }

  Future<void> _toggle(ReminderItem item, bool value) async {
    if (value) {
      final result = await planner.enable(item.id);
      if (result == ReminderEnableResult.conflict && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('فيه تذكير مفعّل تاني بنفس الوقت وبنفس الهدف'),
        ));
      } else if (result == ReminderEnableResult.permissionDenied && mounted) {
        // عيب R4-١٠: الرسالة كانت بتقول للمستخدم يفتح الإعدادات من غير طريق.
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text(
            'محتاج إذن الإشعارات من إعدادات الجهاز عشان التذكير يوصلك',
          ),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: 'افتح الإعدادات',
            onPressed: () => const SystemSettings().openNotificationSettings(),
          ),
        ));
      }
    } else {
      await planner.disable(item.id);
    }
    if (mounted) setState(() {});
  }

  Future<void> _pickTime(ReminderItem item) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: item.hour, minute: item.minute),
      helpText: 'وقت التذكير',
    );
    if (picked == null) return;
    final ok = await planner.setTime(item.id,
        hour: picked.hour, minute: picked.minute);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('الوقت ده فيه تذكير مفعّل بنفس الهدف'),
      ));
    }
    if (mounted) setState(() {});
  }

  Future<void> _addCustom() async {
    final titleController = TextEditingController();
    final bodyController = TextEditingController();
    var hour = 20;
    var minute = 0;
    final days = <int>{};
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('تذكير جديد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleController,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'العنوان'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bodyController,
                  decoration:
                      const InputDecoration(labelText: 'نص الإشعار (اختياري)'),
                ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () async {
                    final picked = await showTimePicker(
                      context: dialogContext,
                      initialTime: TimeOfDay(hour: hour, minute: minute),
                      helpText: 'وقت التذكير',
                    );
                    if (picked != null) {
                      setDialogState(() {
                        hour = picked.hour;
                        minute = picked.minute;
                      });
                    }
                  },
                  icon: const Icon(Icons.schedule),
                  label: Text('الوقت: ${_label(hour, minute)}'),
                ),
                const SizedBox(height: 4),
                const Text('أيام التكرار (فاضية = كل يوم)'),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      FilterChip(
                        label: Text(_weekdayNames[day - 1]),
                        selected: days.contains(day),
                        onSelected: (selected) => setDialogState(() {
                          if (selected) {
                            days.add(day);
                          } else {
                            days.remove(day);
                          }
                        }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    final title = titleController.text.trim();
    if (title.isEmpty) return;
    await planner.addCustom(
      title: title,
      body: bodyController.text.trim(),
      hour: hour,
      minute: minute,
      weekdays: days,
    );
    if (mounted) setState(() {});
  }

  String _label(int hour, int minute) {
    final isPm = hour >= 12;
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    return '${arabicDigits(h12)}:${arabicDigits(minute.toString().padLeft(2, '0'))} ${isPm ? 'م' : 'ص'}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('تذكيرات المواعيد')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustom,
        // لون النص والأيقونة والظل من floatingActionButtonTheme في الثيم.
        icon: const Icon(Icons.add_alarm),
        label: const Text('تذكير جديد'),
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                  child: Text(
                    'تذكير في وقته ما بيقطعش إنصاتك، وبيوقف لوحده وقت ما تكون بتسمع.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                for (final item in plan.items)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(item.title),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(daysLabel(item)),
                          if (item.body.isNotEmpty)
                            Text(
                              item.body,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                        ],
                      ),
                      leading: IconButton(
                        tooltip: 'تغيير الوقت',
                        onPressed: () => _pickTime(item),
                        icon: const Icon(Icons.schedule),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(timeLabel(item)),
                          const SizedBox(width: 4),
                          Switch(
                            value: item.enabled,
                            onChanged: (value) => _toggle(item, value),
                          ),
                          if (item.isCustom)
                            IconButton(
                              tooltip: 'حذف',
                              onPressed: () async {
                                await planner.remove(item.id);
                                if (mounted) setState(() {});
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

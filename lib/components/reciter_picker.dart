import 'package:flutter/material.dart';
import 'package:quran_fi/l10n/reciter_names_ar.dart';
import 'package:quran_fi/models/recitator.dart';

/// نافذة اختيار القارئ مع بحث (بحث القارئ، ١٠ ديسمبر ٢٠٢٦).
///
/// البحث بالعربي أو بالإنجليزي: الاسم المعروض عربي، والاسم اللاتيني من
/// api.quran.com/mp3quran يُبحَث فيه أيضًا لأن بعض الناس بيكتبوه.
class ReciterPickerDialog extends StatefulWidget {
  const ReciterPickerDialog({
    super.key,
    required this.reciters,
    required this.selectedId,
    required this.onPick,
  });

  final List<Recitator> reciters;
  final int selectedId;
  final void Function(Recitator reciter) onPick;

  @override
  State<ReciterPickerDialog> createState() => _ReciterPickerDialogState();
}

class _ReciterPickerDialogState extends State<ReciterPickerDialog> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static String _normalize(String text) => text
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ـ', '')
      .toLowerCase()
      .trim();

  List<Recitator> get _filtered {
    final query = _normalize(_query);
    if (query.isEmpty) return widget.reciters;
    return widget.reciters.where((reciter) {
      final ar = _normalize(reciterNameAr(reciter.name));
      final en = _normalize(reciter.name);
      final style = _normalize(reciter.style ?? '');
      return ar.contains(query) ||
          en.contains(query) ||
          style.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _filtered;
    return Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'ابحث باسم القارئ',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'مسح',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _controller.clear();
                          setState(() => _query = '');
                        },
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (results.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text('مفيش قارئ بالاسم ده',
                  style: theme.textTheme.bodyMedium),
            )
          else
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final reciter = results[index];
                  final isSelected = reciter.id == widget.selectedId;
                  final style = reciter.style;
                  return ListTile(
                    title: Text(reciterNameAr(reciter.name)),
                    subtitle: style == null || style.isEmpty
                        ? null
                        : Text(style == 'Murattal' ? 'مرتل' : 'مجوّد'),
                    trailing: isSelected
                        ? Icon(Icons.check, color: theme.colorScheme.primary)
                        : null,
                    onTap: () => widget.onPick(reciter),
                  );
                },
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('إغلاق'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

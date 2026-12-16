// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:quran_fi/helper/arabic_numbers.dart';
import 'package:quran_fi/l10n/app_localizations.dart';
import 'package:quran_fi/page_manager.dart';
import 'package:quran_fi/services/download_manager.dart';
import 'package:quran_fi/services/service_locator.dart';
import 'package:quran_fi/themes/tarteel_tokens.dart';

/// شاشة حالة التنزيل (FR-25) والتنزيلات المتقدمة (FR-33).
///
/// الحالات: انتظار، تقدّم، نجاح، فشل، إيقاف، وحذف. الاستئناف والإلغاء والحذف
/// الجماعي كلها من الشاشة. التنزيل على أندرويد فقط، والشاشة تقول ذلك صراحة
/// على أي منصة أخرى بدل أزرار لا تعمل.
class DownloadsPage extends StatefulWidget {
  const DownloadsPage({super.key});

  @override
  State<DownloadsPage> createState() => _DownloadsPageState();
}

class _DownloadsPageState extends State<DownloadsPage> {
  late final DownloadManager manager = getIt<DownloadManager>();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await manager.load();
    // بناء لقطات الشاشة فقط: --dart-define=TARTEEL_DEMO_DOWNLOADS=true
    if (DownloadManager.demoSeedEnabled) {
      manager.seedDemoTasks();
    }
  }

  String _statusLabel(AppLocalizations l10n, DownloadStatus status) =>
      switch (status) {
        DownloadStatus.queued => l10n.downloadQueued,
        DownloadStatus.running => l10n.downloadRunning,
        DownloadStatus.paused => l10n.downloadPaused,
        DownloadStatus.done => l10n.downloadDone,
        DownloadStatus.failed => l10n.downloadFailed,
      };

  IconData _statusIcon(DownloadStatus status) => switch (status) {
        DownloadStatus.queued => Icons.schedule,
        DownloadStatus.running => Icons.downloading,
        DownloadStatus.paused => Icons.pause_circle_outline,
        DownloadStatus.done => Icons.check_circle_outline,
        DownloadStatus.failed => Icons.error_outline,
      };

  Color _statusColor(BuildContext context, DownloadStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      DownloadStatus.failed => scheme.error,
      DownloadStatus.done => scheme.primary,
      _ => scheme.onSurface,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.downloads,
          style: TextStyle(
            fontFamily: TarteelTokens.headingFontFamily,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: manager,
        builder: (context, _) {
          final tasks = manager.tasks;
          return ListView(
            padding: const EdgeInsets.symmetric(
                horizontal: TarteelTokens.spaceLg,
                vertical: TarteelTokens.spaceMd),
            children: [
              if (!manager.isSupported) _platformNote(context, l10n),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.downloadsCount(
                          tasks.length, l10n.digits(tasks.length)),
                      style: TextStyle(
                        fontFamily: TarteelTokens.bodyFontFamily,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  if (tasks.isNotEmpty)
                    TextButton.icon(
                      onPressed: manager.deleteAll,
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: Text(l10n.deleteAllDownloads),
                      style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        minimumSize: const Size(48, 48),
                      ),
                    ),
                ],
              ),
              if (tasks.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: TarteelTokens.spaceXl),
                  child: Center(
                    child: Column(
                      children: [
                        Text(
                          l10n.downloadsEmpty,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: TarteelTokens.spaceSm),
                        // قبل ت٣ مكنش فيه أي مكان في التطبيق بيطلب تنزيل،
                        // فالشاشة كانت تفضل فاضية بلا سبب مفهوم.
                        Text(
                          l10n.downloadsEmptyHint,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: TarteelTokens.bodyFontFamily,
                            fontSize: 13,
                            height: 1.6,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final task in tasks) _taskTile(context, l10n, task),
            ],
          );
        },
      ),
    );
  }

  Widget _platformNote(BuildContext context, AppLocalizations l10n) =>
      Container(
        padding: const EdgeInsets.all(TarteelTokens.spaceMd),
        margin: const EdgeInsets.only(bottom: TarteelTokens.spaceMd),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondary,
          borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.android, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: TarteelTokens.spaceSm),
            Expanded(
              child: Text(
                l10n.downloadsAndroidOnly,
                style: TextStyle(
                  fontFamily: TarteelTokens.bodyFontFamily,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      );

  /// اسم السورة بالعربي لو متاح، وإلا رقمها.
  String _surahLabel(AppLocalizations l10n, int surahId) {
    if (getIt.isRegistered<PageManager>()) {
      final surahs = getIt<PageManager>().surahs;
      if (surahId >= 1 && surahId <= surahs.length) {
        return surahs[surahId - 1].arabicTitle;
      }
    }
    return l10n.downloadSurahTitle(l10n.digits(surahId));
  }

  Widget _taskTile(
      BuildContext context, AppLocalizations l10n, DownloadTask task) {
    final scheme = Theme.of(context).colorScheme;
    final canPause = task.status == DownloadStatus.running;
    final canResume = task.status == DownloadStatus.paused ||
        task.status == DownloadStatus.failed;
    return Container(
      margin: const EdgeInsets.only(bottom: TarteelTokens.spaceSm),
      padding: const EdgeInsets.all(TarteelTokens.spaceMd),
      decoration: BoxDecoration(
        color: scheme.secondary,
        borderRadius: BorderRadius.circular(TarteelTokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_statusIcon(task.status),
                  color: _statusColor(context, task.status)),
              const SizedBox(width: TarteelTokens.spaceSm),
              Expanded(
                child: Text(
                  _surahLabel(l10n, task.surahId),
                  style: TextStyle(
                    fontFamily: TarteelTokens.bodyFontFamily,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              if (canPause)
                IconButton(
                  tooltip: l10n.downloadPause,
                  onPressed: () => manager.pause(task),
                  icon: const Icon(Icons.pause),
                ),
              if (canResume)
                IconButton(
                  tooltip: task.status == DownloadStatus.failed
                      ? l10n.downloadRetry
                      : l10n.downloadResume,
                  onPressed: () => manager.resume(task),
                  icon: Icon(task.status == DownloadStatus.failed
                      ? Icons.refresh
                      : Icons.play_arrow),
                ),
              IconButton(
                // R6: المهمة المكتملة مش «إلغاء»، ده حذف للملف المنزّل.
                tooltip: task.status == DownloadStatus.done
                    ? l10n.downloadDelete
                    : l10n.downloadCancel,
                onPressed: () => manager.cancel(task),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: TarteelTokens.spaceXs),
          Text(
            _statusLabel(l10n, task.status),
            style: TextStyle(
              fontFamily: TarteelTokens.bodyFontFamily,
              fontSize: 13,
              color: _statusColor(context, task.status),
            ),
          ),
          if (task.status == DownloadStatus.running ||
              task.status == DownloadStatus.paused) ...[
            const SizedBox(height: TarteelTokens.spaceXs),
            ClipRRect(
              borderRadius: BorderRadius.circular(TarteelTokens.radiusSm),
              child: LinearProgressIndicator(
                value: task.fraction,
                minHeight: 6,
                backgroundColor: scheme.surface,
                color: scheme.primary,
              ),
            ),
          ],
          if (task.error != null) ...[
            const SizedBox(height: TarteelTokens.spaceXs),
            Text(
              task.error!,
              style: TextStyle(
                fontFamily: TarteelTokens.bodyFontFamily,
                fontSize: 12,
                color: scheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

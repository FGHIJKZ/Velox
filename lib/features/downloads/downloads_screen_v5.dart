import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/i18n/app_strings_v1_4_4.dart';
import '../../core/models/download_task_v4.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';
import 'download_controller_v4.dart';

class DownloadsScreenV5 extends ConsumerWidget {
  const DownloadsScreenV5({super.key});

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final gb = bytes / (1024 * 1024 * 1024);
    if (gb >= 1) return '${gb.toStringAsFixed(2)} GB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(appStringsProviderV144);
    final downloadsAsync = ref.watch(downloadControllerProviderV4);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(title: Text(s.navDownloads)),
      body: downloadsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (tasks) {
          if (tasks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: VeloxColors.surface,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: VeloxColors.glassBorder),
                      ),
                      child: const Icon(
                        Icons.download_for_offline_outlined,
                        size: 36,
                        color: VeloxColors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      s.noDownloadsTitle,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.noDownloadsHint,
                      style: const TextStyle(
                        color: VeloxColors.mutedForeground,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final totalBytes =
              tasks.fold<int>(0, (sum, t) => sum + t.bytesDownloaded);
          final pendingSyncCount = tasks.where((t) => t.pendingSync).length;

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 114),
            itemCount: tasks.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index == 0) {
                return Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: VeloxColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: VeloxColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.sd_storage_rounded,
                        color: VeloxColors.accent,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '${s.itemsCount(tasks.length)} • ${_formatBytes(totalBytes)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (pendingSyncCount > 0)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final synced = await ref
                                .read(downloadControllerProviderV4.notifier)
                                .syncPendingProgress();
                            if (context.mounted && synced > 0) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.syncedToast(synced))),
                              );
                            }
                          },
                          icon: const Icon(Icons.sync_rounded, size: 16),
                          label: Text(s.syncNow),
                        ),
                    ],
                  ),
                );
              }
              final task = tasks[index - 1];
              return _DownloadTileV5(
                s: s,
                task: task,
                allTasks: tasks,
                formatBytes: _formatBytes,
              );
            },
          );
        },
      ),
    );
  }
}

class _DownloadTileV5 extends ConsumerWidget {
  const _DownloadTileV5({
    required this.s,
    required this.task,
    required this.allTasks,
    required this.formatBytes,
  });

  final AppStrings s;
  final DownloadTask task;
  final List<DownloadTask> allTasks;
  final String Function(int) formatBytes;

  void _playOffline(BuildContext context) {
    final queue = task.seriesName != null
        ? allTasks
            .where((t) =>
                t.status == DownloadStatus.completed &&
                t.seriesName == task.seriesName)
            .toList()
        : <DownloadTask>[task];
    queue.sort((a, b) {
      final sc = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
      if (sc != 0) return sc;
      return (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
    });
    context.push(
      '/player',
      extra: PlayerArgs.offline(task: task, offlineQueue: queue),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(downloadControllerProviderV4.notifier);
    final isDone = task.status == DownloadStatus.completed;
    final isDownloading = task.status == DownloadStatus.downloading;

    return Container(
      decoration: BoxDecoration(
        color: VeloxColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VeloxColors.glassBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: isDone ? () => _playOffline(context) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 66,
                  height: 96,
                  child: PosterImage(localPath: task.localPosterPath),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.displayLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        PillTag(label: task.serverName),
                        PillTag(
                          label: task.status.name.toUpperCase(),
                          color: isDone
                              ? const Color(0xFF166534)
                              : VeloxColors.elevated,
                        ),
                        if (task.pendingSync)
                          PillTag(
                            label: s.pendingSyncBadge,
                            color: const Color(0xFF1E3A8A),
                          ),
                      ],
                    ),
                    if (task.totalBytes > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${formatBytes(task.bytesDownloaded)} / ${formatBytes(task.totalBytes)}',
                        style: const TextStyle(
                          color: VeloxColors.mutedForeground,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    if (task.errorMessage != null &&
                        task.status == DownloadStatus.failed)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          task.errorMessage!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: VeloxColors.destructive,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (!isDone) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: task.totalBytes > 0 ? task.progress : null,
                          minHeight: 5,
                          backgroundColor: VeloxColors.elevated,
                          valueColor: const AlwaysStoppedAnimation(
                            VeloxColors.accent,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (isDone)
                IconButton(
                  icon: const Icon(
                    Icons.play_circle_filled_rounded,
                    color: VeloxColors.accent,
                    size: 34,
                  ),
                  onPressed: () => _playOffline(context),
                )
              else if (isDownloading)
                IconButton(
                  icon: const Icon(Icons.pause_circle_outline_rounded),
                  onPressed: () => notifier.pauseDownload(task.id),
                )
              else
                IconButton(
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: () => notifier.resumeDownload(task.id),
                ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: VeloxColors.mutedForeground,
                ),
                onPressed: () => notifier.deleteDownload(task.id),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v4.dart';
import '../../core/models/download_task_v4.dart';
import '../../shared/widgets/glass_components_v3.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';
import 'download_controller_v4.dart';

class DownloadsScreenV3 extends ConsumerWidget {
  const DownloadsScreenV3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadsAsync = ref.watch(downloadControllerProviderV4);

    return Scaffold(
      backgroundColor: VeloxColors.background,
      appBar: AppBar(title: const Text('Downloads')),
      body: downloadsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: VeloxColors.accent),
        ),
        error: (e, _) => Center(child: Text('Error loading downloads: $e')),
        data: (tasks) {
          if (tasks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: VeloxColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: VeloxColors.glassBorder),
                      ),
                      child: const Icon(
                        Icons.download_for_offline_outlined,
                        size: 34,
                        color: VeloxColors.mutedForeground,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No Offline Downloads Yet',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Open any movie or episode and tap Download to watch offline with subtitles.',
                      style: TextStyle(color: VeloxColors.mutedForeground),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            itemCount: tasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final task = tasks[index];
              return _DownloadTileV3(task: task, allTasks: tasks);
            },
          );
        },
      ),
    );
  }
}

class _DownloadTileV3 extends ConsumerWidget {
  const _DownloadTileV3({required this.task, required this.allTasks});

  final DownloadTask task;
  final List<DownloadTask> allTasks;

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final gb = bytes / (1024 * 1024 * 1024);
    if (gb >= 1) return '${gb.toStringAsFixed(2)} GB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _playOffline(BuildContext context) {
    final queue = task.seriesName != null
        ? allTasks
            .where((t) =>
                t.status == DownloadStatus.completed &&
                t.seriesName == task.seriesName)
            .toList()
        : <DownloadTask>[task];
    queue.sort((a, b) {
      final s = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
      if (s != 0) return s;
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
                      ],
                    ),
                    if (task.totalBytes > 0) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${_formatBytes(task.bytesDownloaded)} / ${_formatBytes(task.totalBytes)}',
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
              const SizedBox(width: 8),
              if (isDone)
                IconButton(
                  tooltip: 'Play offline',
                  icon: const Icon(
                    Icons.play_circle_filled_rounded,
                    color: VeloxColors.accent,
                    size: 34,
                  ),
                  onPressed: () => _playOffline(context),
                )
              else if (isDownloading)
                IconButton(
                  tooltip: 'Pause',
                  icon: const Icon(Icons.pause_circle_outline_rounded),
                  onPressed: () => notifier.pauseDownload(task.id),
                )
              else
                IconButton(
                  tooltip: 'Resume',
                  icon: const Icon(Icons.play_arrow_rounded),
                  onPressed: () => notifier.resumeDownload(task.id),
                ),
              IconButton(
                tooltip: 'Delete download',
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

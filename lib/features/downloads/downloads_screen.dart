import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/models/download_task.dart';
import '../../shared/widgets/poster_image.dart';
import '../player/player_args.dart';
import 'download_controller.dart';

class DownloadsScreen extends ConsumerWidget {
  const DownloadsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloadsAsync = ref.watch(downloadControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Downloads')),
      body: downloadsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading downloads: $e')),
        data: (tasks) {
          if (tasks.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.download_for_offline_outlined,
                      size: 56,
                      color: KinoColors.mutedForeground,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'No Offline Downloads Yet',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Open any movie or episode and tap Download to watch offline with subtitles.',
                      style: TextStyle(color: KinoColors.mutedForeground),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: tasks.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final task = tasks[index];
              return _DownloadTile(task: task, allTasks: tasks);
            },
          );
        },
      ),
    );
  }
}

class _DownloadTile extends ConsumerWidget {
  const _DownloadTile({required this.task, required this.allTasks});

  final DownloadTask task;
  final List<DownloadTask> allTasks;

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final gb = bytes / (1024 * 1024 * 1024);
    if (gb >= 1) return '${gb.toStringAsFixed(2)} GB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _playOffline(BuildContext context) {
    // Build offline series queue if this is a downloaded episode.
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
    final notifier = ref.read(downloadControllerProvider.notifier);
    final isDone = task.status == DownloadStatus.completed;
    final isDownloading = task.status == DownloadStatus.downloading;

    return Container(
      decoration: BoxDecoration(
        color: KinoColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: isDone ? () => _playOffline(context) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 64,
                  height: 92,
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
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${task.serverName} • ${task.status.name.toUpperCase()}'
                      '${task.totalBytes > 0 ? ' • ${_formatBytes(task.bytesDownloaded)} / ${_formatBytes(task.totalBytes)}' : ''}',
                      style: const TextStyle(
                        color: KinoColors.mutedForeground,
                        fontSize: 12,
                      ),
                    ),
                    if (task.errorMessage != null &&
                        task.status == DownloadStatus.failed)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          task.errorMessage!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: KinoColors.destructive,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    if (!isDone) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: task.totalBytes > 0 ? task.progress : null,
                        backgroundColor: Colors.white12,
                        valueColor:
                            const AlwaysStoppedAnimation(KinoColors.accent),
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
                    color: KinoColors.accent,
                    size: 32,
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
                  color: KinoColors.mutedForeground,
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

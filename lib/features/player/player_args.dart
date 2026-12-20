import '../../core/models/download_task_v4.dart';
import '../../core/models/media_item_v1_4_6.dart';

enum PlayerEngine { mpv, exo }

/// Arguments passed to the VideoPlayerScreen for either online or offline playback.
class PlayerArgs {
  const PlayerArgs.online({
    required this.item,
    this.mediaSourceId,
    this.startFromBeginning = false,
    this.episodeQueue = const [],
    this.engine = PlayerEngine.mpv,
  })  : offlineTask = null,
        offlineQueue = const [];

  const PlayerArgs.offline({
    required DownloadTask task,
    this.offlineQueue = const [],
    this.startFromBeginning = false,
    this.engine = PlayerEngine.mpv,
  })  : offlineTask = task,
        item = null,
        mediaSourceId = null,
        episodeQueue = const [];

  final MediaItem? item;
  final String? mediaSourceId;
  final List<MediaItem> episodeQueue;

  final DownloadTask? offlineTask;
  final List<DownloadTask> offlineQueue;

  final bool startFromBeginning;
  final PlayerEngine engine;

  bool get isOffline => offlineTask != null;
}

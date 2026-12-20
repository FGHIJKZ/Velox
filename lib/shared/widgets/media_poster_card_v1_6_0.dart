import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/app_settings_v1_6_1.dart';

import '../../app/theme_v1_6_5.dart';
import '../../core/models/media_item_v1_4_6.dart';
import 'focusable_card.dart';
import 'poster_image.dart';

/// Compact Yamby-style poster card:
/// - Bottom-right diagonal corner ribbon for community rating (never blocks top cover-art badges)
/// - Top-right blue/indigo pill badge for Series episode count
/// - Optional top-left Rank Crest (#1-#10) or multi-version pill
/// - Title + Year always displayed underneath
class MediaPosterCardV160 extends ConsumerWidget {
  const MediaPosterCardV160({
    super.key,
    required this.item,
    required this.imageUrl,
    required this.onTap,
    this.onLongPress,
    this.headers,
    this.rank,
    this.topLeftLabel,
    this.topLeftColor,
    this.width,
    this.posterHeight,
  });

  final MediaItem item;
  final String? imageUrl;
  final Map<String, String>? headers;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final int? rank;
  final String? topLeftLabel;
  final Color? topLeftColor;
  final double? width;
  final double? posterHeight;

  Gradient? get _crestGradient {
    if (rank == 1) return VeloxColors.goldRankGradient;
    if (rank == 2) return VeloxColors.silverRankGradient;
    if (rank == 3) return VeloxColors.bronzeRankGradient;
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showRatingPref = ref.watch(appSettingsProviderV161.select((s) => s.showRatingOnPoster));
    final showRank = rank != null;
    final isTop3 = showRank && rank! <= 3;
    final showEpCount =
        item.isSeries && item.episodeCount != null && item.episodeCount! > 0;
    final showRating = showRatingPref && item.communityRating != null && item.communityRating! > 0;

    final poster = FocusableCard(
      borderRadius: 13,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        decoration: BoxDecoration(
          color: VeloxColors.surface,
          borderRadius: BorderRadius.circular(13),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: rank == 1
                ? VeloxColors.amber.withValues(alpha: 0.72)
                : VeloxColors.glassBorder,
            width: rank == 1 ? 1.3 : 0.9,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PosterImage(imageUrl: imageUrl, headers: headers),
            // Holographic sheen on #1
            if (rank == 1)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        Colors.white.withValues(alpha: 0.16),
                        Colors.transparent,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            // Top-left: Rank crest OR custom label OR multi-version badge
            if (showRank)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    gradient: _crestGradient,
                    color: isTop3
                        ? null
                        : VeloxColors.surface.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isTop3
                          ? Colors.white.withValues(alpha: 0.5)
                          : VeloxColors.glassBorder,
                    ),
                  ),
                  child: Text(
                    '#$rank',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      color: isTop3
                          ? const Color(0xFF0D1019)
                          : VeloxColors.foreground,
                    ),
                  ),
                ),
              )
            else if (topLeftLabel != null && topLeftLabel!.isNotEmpty)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: topLeftColor ?? Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    topLeftLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              )
            else if (item.versionCount > 1)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: VeloxColors.accent.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${item.versionCount}x',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            // Top-right: Series episode count badge (blue/indigo pill like Yamby)
            if (showEpCount)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2.5,
                  ),
                  decoration: BoxDecoration(
                    color: VeloxColors.accentDeep.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(7),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${item.episodeCount}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            // Bottom-right: Diagonal rating corner ribbon (like Yamby)
            if (showRating)
              Positioned(
                right: -20,
                bottom: 7,
                child: Transform.rotate(
                  angle: -math.pi / 4,
                  child: Container(
                    width: 68,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0).withValues(alpha: 0.94),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x88000000),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      item.communityRating!.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0D1019),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (posterHeight != null)
          SizedBox(width: width, height: posterHeight, child: poster)
        else
          Expanded(child: poster),
        const SizedBox(height: 6),
        Text(
          item.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: VeloxColors.foreground,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          item.yearOrTypeLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            color: VeloxColors.mutedForeground,
          ),
        ),
      ],
    );

    if (width != null) {
      return SizedBox(width: width, child: content);
    }
    return content;
  }
}

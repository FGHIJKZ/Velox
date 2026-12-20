import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_5.dart';

class PosterImage extends StatelessWidget {
  const PosterImage({
    super.key,
    this.imageUrl,
    this.localPath,
    this.headers,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.placeholderIcon = Icons.movie_outlined,
  });

  final String? imageUrl;
  final String? localPath;
  final Map<String, String>? headers;
  final BoxFit fit;
  final Alignment alignment;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    if (localPath != null && localPath!.isNotEmpty) {
      final file = File(localPath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: fit,
          alignment: alignment,
          errorBuilder: (_, _, _) => _placeholder(),
        );
      }
    }

    if (imageUrl == null || imageUrl!.isEmpty) {
      return _placeholder();
    }

    return CachedNetworkImage(
      imageUrl: imageUrl!,
      httpHeaders: headers,
      fit: fit,
      alignment: alignment,
      fadeInDuration: const Duration(milliseconds: 180),
      placeholder: (_, _) => _placeholder(),
      errorWidget: (_, _, _) => _placeholder(),
    );
  }

  Widget _placeholder() {
    return Container(
      color: VeloxColors.elevated,
      alignment: Alignment.center,
      child: Icon(
        placeholderIcon,
        color: VeloxColors.mutedForeground.withValues(alpha: 0.45),
        size: 32,
      ),
    );
  }
}

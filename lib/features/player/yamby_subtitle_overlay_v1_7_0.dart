import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';

/// Dynamically registers a user-selected `.ttf`/`.otf` file as a Flutter font
/// family so custom subtitle fonts work immediately in [YambySubtitleOverlayV170].
Future<String?> loadCustomSubtitleFont(String? filePath) async {
  if (filePath == null || filePath.trim().isEmpty) return null;
  try {
    final file = File(filePath);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length < 256) return null;
    final family = 'VeloxCustomSub_${filePath.hashCode.abs()}';
    final loader = FontLoader(family)
      ..addFont(Future.value(ByteData.sublistView(bytes)));
    await loader.load();
    return family;
  } catch (_) {
    return null;
  }
}

/// Yamby-grade Dual-Layer Vector-Stroke Subtitle Overlay for MPV (`media_kit`).
///
/// Why this replaces `media_kit_video`'s built-in `SubtitleView`:
/// 1. Draws a true `PaintingStyle.stroke` round-join vector outline behind crisp
///    fill text + subtle 1px drop shadow — razor-sharp on Thai vowels & tone marks,
///    matching Yamby's `libass` visual clarity with zero blurry glow.
/// 2. Scales cleanly to video height (`height * (fontSize / 1000)`), eliminating
///    `media_kit_video`'s tiny `sqrt(area)` shrinkage on phones.
/// 3. Updates bottom margin, size, color, border, and background live with zero lag.
/// 4. Renders optional Dual Subtitles (`secondary-sub-text`) cleanly at the top.
class YambySubtitleOverlayV170 extends StatefulWidget {
  const YambySubtitleOverlayV170({
    super.key,
    required this.player,
    required this.fontSize,
    required this.color,
    required this.borderSize,
    required this.shadowOffset,
    required this.bottomPadding,
    required this.showBackground,
    this.secondaryText,
    this.customFontFamily,
    this.inPipMode = false,
  });

  final Player player;
  final double fontSize;
  final Color color;
  final double borderSize;
  final double shadowOffset;
  final double bottomPadding;
  final bool showBackground;
  final ValueListenable<String>? secondaryText;
  final String? customFontFamily;
  final bool inPipMode;

  @override
  State<YambySubtitleOverlayV170> createState() =>
      _YambySubtitleOverlayV170State();
}

class _YambySubtitleOverlayV170State extends State<YambySubtitleOverlayV170> {
  late List<String> _lines = widget.player.state.subtitle;
  StreamSubscription<List<String>>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.player.stream.subtitle.listen((value) {
      if (mounted) setState(() => _lines = value);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String _cleanText(List<String> lines) {
    final cleaned = <String>[];
    for (final raw in lines) {
      final t = raw.trim();
      if (t.isNotEmpty) cleaned.add(t);
    }
    return cleaned.join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final primaryText = _cleanText(_lines);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final h = constraints.maxHeight;
          final effectiveSize = widget.inPipMode
              ? (h * 0.075).clamp(11.0, 18.0)
              : (h * (widget.fontSize / 1000.0)).clamp(13.0, 64.0);
          final secondarySize = (effectiveSize * 0.84).clamp(11.0, 48.0);
          final strokeWidth =
              (widget.borderSize * (effectiveSize / 18.0)).clamp(0.0, 8.0);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Top secondary subtitle (Dual Subtitles)
              if (widget.secondaryText != null && !widget.inPipMode)
                ValueListenableBuilder<String>(
                  valueListenable: widget.secondaryText!,
                  builder: (_, sec, _) {
                    final secClean = sec.trim();
                    if (secClean.isEmpty) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 18, 28, 0),
                        child: _VectorStrokeSubtitleText(
                          text: secClean,
                          fontSize: secondarySize,
                          color: widget.color.withValues(alpha: 0.92),
                          strokeWidth: strokeWidth * 0.88,
                          shadowOffset: widget.shadowOffset,
                          showBackground: widget.showBackground,
                          fontFamily: widget.customFontFamily,
                        ),
                      ),
                    );
                  },
                ),
              // Bottom primary subtitle
              if (primaryText.isNotEmpty)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: AnimatedPadding(
                    duration: const Duration(milliseconds: 120),
                    padding: EdgeInsets.fromLTRB(
                      24,
                      0,
                      24,
                      widget.inPipMode ? 8 : widget.bottomPadding + 10,
                    ),
                    child: _VectorStrokeSubtitleText(
                      text: primaryText,
                      fontSize: effectiveSize,
                      color: widget.color,
                      strokeWidth: strokeWidth,
                      shadowOffset: widget.shadowOffset,
                      showBackground: widget.showBackground,
                      fontFamily: widget.customFontFamily,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _VectorStrokeSubtitleText extends StatelessWidget {
  const _VectorStrokeSubtitleText({
    required this.text,
    required this.fontSize,
    required this.color,
    required this.strokeWidth,
    required this.shadowOffset,
    required this.showBackground,
    this.fontFamily,
  });

  final String text;
  final double fontSize;
  final Color color;
  final double strokeWidth;
  final double shadowOffset;
  final bool showBackground;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      height: 1.32,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.1,
    );

    final content = Stack(
      alignment: Alignment.center,
      children: [
        if (strokeWidth > 0.05)
          Text(
            text,
            textAlign: TextAlign.center,
            style: baseStyle.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = strokeWidth
                ..strokeJoin = StrokeJoin.round
                ..strokeCap = StrokeCap.round
                ..color = const Color(0xF2000000),
            ),
          ),
        Text(
          text,
          textAlign: TextAlign.center,
          style: baseStyle.copyWith(
            color: color,
            shadows: shadowOffset > 0.05
                ? [
                    Shadow(
                      offset: Offset(0, shadowOffset),
                      blurRadius: shadowOffset * 1.4,
                      color: const Color(0xCC000000),
                    ),
                  ]
                : null,
          ),
        ),
      ],
    );

    if (!showBackground) return content;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xA8000000),
        borderRadius: BorderRadius.circular(8),
      ),
      child: content,
    );
  }
}

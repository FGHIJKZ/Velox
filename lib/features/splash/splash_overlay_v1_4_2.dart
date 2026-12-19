import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';

/// Cinematic OLED Indigo-Violet app launch overlay (~1.2s).
/// Overlays the live app so Home loads underneath with zero extra wait.
class SplashOverlayV142 extends StatefulWidget {
  const SplashOverlayV142({super.key, required this.child});

  final Widget child;

  @override
  State<SplashOverlayV142> createState() => _SplashOverlayV142State();
}

class _SplashOverlayV142State extends State<SplashOverlayV142>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1220),
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _dismissed = true);
      }
    });
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            final t = _ctrl.value;

            // Ambient radial glow bloom (0.0 -> 0.65)
            final glowT = Curves.easeOutCubic.transform((t / 0.65).clamp(0.0, 1.0));
            final glowScale = 0.45 + glowT * 0.72;
            final glowOpacity = (glowT * 0.9).clamp(0.0, 0.9);

            // Icon spring pop-in (0.04 -> 0.48)
            final iconT = Curves.easeOutBack
                .transform(((t - 0.04) / 0.44).clamp(0.0, 1.0));
            final iconOpacity = ((t - 0.04) / 0.22).clamp(0.0, 1.0);
            final iconScale = 0.68 + iconT * 0.32;

            // Diagonal holographic sheen sweep (0.34 -> 0.74)
            final sheenT = Curves.easeInOutCubic
                .transform(((t - 0.34) / 0.40).clamp(0.0, 1.0));

            // Wordmark slide + fade (0.24 -> 0.58)
            final wordT = Curves.easeOutCubic
                .transform(((t - 0.24) / 0.34).clamp(0.0, 1.0));

            // Subtitle slide + fade (0.34 -> 0.64)
            final subT = Curves.easeOutCubic
                .transform(((t - 0.34) / 0.30).clamp(0.0, 1.0));

            // Exit zoom-out + fade-out (0.76 -> 1.0)
            final exitT = Curves.easeInOutCubic
                .transform(((t - 0.76) / 0.24).clamp(0.0, 1.0));
            final overallOpacity = (1.0 - exitT).clamp(0.0, 1.0);
            final overallScale = 1.0 + exitT * 0.09;

            return IgnorePointer(
              ignoring: exitT > 0.3,
              child: Opacity(
                opacity: overallOpacity,
                child: Transform.scale(
                  scale: overallScale,
                  child: ColoredBox(
                    color: VeloxColors.background,
                    child: Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Transform.scale(
                            scale: glowScale,
                            child: Opacity(
                              opacity: glowOpacity,
                              child: Container(
                                width: 250,
                                height: 250,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      VeloxColors.accent.withValues(alpha: 0.42),
                                      VeloxColors.violet.withValues(alpha: 0.16),
                                      Colors.transparent,
                                    ],
                                    stops: const [0.0, 0.45, 0.75],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Opacity(
                                opacity: iconOpacity,
                                child: Transform.scale(
                                  scale: iconScale,
                                  child: Container(
                                    width: 86,
                                    height: 86,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFF161A29),
                                          Color(0xFF090B12),
                                        ],
                                      ),
                                      border: Border.all(
                                        color: VeloxColors.accent
                                            .withValues(alpha: 0.6),
                                        width: 1.5,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: VeloxColors.accent
                                              .withValues(alpha: 0.36),
                                          blurRadius: 28,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Center(
                                          child: ShaderMask(
                                            shaderCallback: (rect) =>
                                                const LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [
                                                Color(0xFFA9ACFF),
                                                VeloxColors.accent,
                                                VeloxColors.violet,
                                              ],
                                            ).createShader(rect),
                                            child: const Icon(
                                              Icons.play_arrow_rounded,
                                              size: 52,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        // Diagonal sheen sweep
                                        if (t >= 0.34 && t <= 0.76)
                                          Positioned(
                                            left: -90 + sheenT * 230,
                                            top: -20,
                                            bottom: -20,
                                            width: 46,
                                            child: Transform.rotate(
                                              angle: math.pi / 12,
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: [
                                                      Colors.transparent,
                                                      Colors.white.withValues(
                                                        alpha: 0.42,
                                                      ),
                                                      Colors.transparent,
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 18),
                              Opacity(
                                opacity: wordT,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - wordT) * 12),
                                  child: ShaderMask(
                                    shaderCallback: (rect) =>
                                        const LinearGradient(
                                      colors: [
                                        Colors.white,
                                        Color(0xFFA9ACFF),
                                        Color(0xFFD3A6FF),
                                      ],
                                    ).createShader(rect),
                                    child: const Text(
                                      'VELOX',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 6.5,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Opacity(
                                opacity: subT,
                                child: Transform.translate(
                                  offset: Offset(0, (1 - subT) * 8),
                                  child: const Text(
                                    'CINEMA STREAMING',
                                    style: TextStyle(
                                      color: VeloxColors.mutedForeground,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 2.6,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

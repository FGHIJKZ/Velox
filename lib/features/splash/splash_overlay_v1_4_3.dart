import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';
import '../home/home_screen_v1_4_3.dart';

/// Cinematic OLED Indigo-Violet app launch overlay (~1.85s).
/// Waits smoothly for Home data/cache to be ready (up to 2.6s max)
/// before zoom-fading into the already-rendered Home screen.
class SplashOverlayV143 extends ConsumerStatefulWidget {
  const SplashOverlayV143({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SplashOverlayV143> createState() => _SplashOverlayV143State();
}

class _SplashOverlayV143State extends ConsumerState<SplashOverlayV143>
    with TickerProviderStateMixin {
  late final AnimationController _introCtrl;
  late final AnimationController _exitCtrl;
  Timer? _maxWaitTimer;
  bool _introDone = false;
  bool _exiting = false;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _introCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    );
    _exitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );

    _introCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _introDone = true;
        _tryStartExit();
      }
    });
    _exitCtrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _dismissed = true);
      }
    });

    _maxWaitTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted && !_exiting) _startExit();
    });

    _introCtrl.forward();
  }

  void _tryStartExit() {
    if (_exiting || !_introDone) return;
    if (ref.read(homeReadyProviderV143)) {
      _startExit();
    }
  }

  void _startExit() {
    if (_exiting) return;
    _exiting = true;
    _maxWaitTimer?.cancel();
    _exitCtrl.forward();
  }

  @override
  void dispose() {
    _maxWaitTimer?.cancel();
    _introCtrl.dispose();
    _exitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) return widget.child;

    ref.listen<bool>(homeReadyProviderV143, (_, ready) {
      if (ready && _introDone && !_exiting) {
        _startExit();
      }
    });

    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: Listenable.merge([_introCtrl, _exitCtrl]),
          builder: (context, _) {
            final t = _introCtrl.value;
            final exitT = Curves.easeInOutCubic.transform(_exitCtrl.value);

            final glowT =
                Curves.easeOutCubic.transform((t / 0.72).clamp(0.0, 1.0));
            final glowScale = 0.45 + glowT * 0.75;
            final glowOpacity = (glowT * 0.92).clamp(0.0, 0.92);

            final iconT = Curves.easeOutBack
                .transform(((t - 0.05) / 0.46).clamp(0.0, 1.0));
            final iconOpacity = ((t - 0.05) / 0.24).clamp(0.0, 1.0);
            final iconScale = 0.68 + iconT * 0.32;

            final sheenT = Curves.easeInOutCubic
                .transform(((t - 0.42) / 0.44).clamp(0.0, 1.0));

            final wordT = Curves.easeOutCubic
                .transform(((t - 0.28) / 0.36).clamp(0.0, 1.0));
            final subT = Curves.easeOutCubic
                .transform(((t - 0.40) / 0.32).clamp(0.0, 1.0));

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
                                width: 260,
                                height: 260,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      VeloxColors.accent.withValues(alpha: 0.44),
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
                                    width: 88,
                                    height: 88,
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
                                              size: 54,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                        if (t >= 0.42 && t <= 0.88)
                                          Positioned(
                                            left: -90 + sheenT * 240,
                                            top: -20,
                                            bottom: -20,
                                            width: 48,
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

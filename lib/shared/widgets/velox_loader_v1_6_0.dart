import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_6.dart';
import '../../core/services/app_settings_v1_6_1.dart';

/// 120FPS pure-vector custom loading animation supporting 6 selectable styles.
class VeloxLoaderV160 extends ConsumerStatefulWidget {
  const VeloxLoaderV160({
    super.key,
    this.styleOverride,
    this.size = 44,
  });

  final VeloxLoaderStyle? styleOverride;
  final double size;

  @override
  ConsumerState<VeloxLoaderV160> createState() => _VeloxLoaderV160State();
}

class _VeloxLoaderV160State extends ConsumerState<VeloxLoaderV160>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final VeloxLoaderStyle style = widget.styleOverride ??
        ref.watch(appSettingsProviderV161.select((s) => s.loaderStyle));

    if (style == VeloxLoaderStyle.ring) {
      return SizedBox(
        width: widget.size * 0.72,
        height: widget.size * 0.72,
        child: const CircularProgressIndicator(
          strokeWidth: 2.8,
          color: VeloxColors.accent,
        ),
      );
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _VeloxLoaderPainter(style: style, t: _ctrl.value),
        ),
      ),
    );
  }
}

class _VeloxLoaderPainter extends CustomPainter {
  const _VeloxLoaderPainter({required this.style, required this.t});

  final VeloxLoaderStyle style;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide / 2;

    switch (style) {
      case VeloxLoaderStyle.morphBlob:
        _paintMorphBlob(canvas, c, r);
      case VeloxLoaderStyle.pacman:
        _paintPacman(canvas, c, r);
      case VeloxLoaderStyle.threeDots:
        _paintThreeDots(canvas, c, r);
      case VeloxLoaderStyle.fourDots:
        _paintFourDots(canvas, c, r);
      case VeloxLoaderStyle.solarOrbit:
        _paintSolarOrbit(canvas, c, r);
      case VeloxLoaderStyle.ring:
        break;
    }
  }

  void _paintMorphBlob(Canvas canvas, Offset c, double r) {
    final paint = Paint()
      ..color = const Color(0xFF93C5FD)
      ..style = PaintingStyle.fill;
    final lobes = 8;
    final morph = (math.sin(t * 2 * math.pi) + 1) / 2;
    final rot = t * 2 * math.pi;
    final path = Path();
    const steps = 72;
    for (int i = 0; i <= steps; i++) {
      final a = (i / steps) * 2 * math.pi;
      final wave = math.sin(a * lobes) * (r * 0.14 * morph);
      final oval = math.cos(a * 2) * (r * 0.12 * (1 - morph));
      final rad = r * 0.62 + wave + oval;
      final x = c.dx + math.cos(a + rot) * rad;
      final y = c.dy + math.sin(a + rot) * rad;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  void _paintPacman(Canvas canvas, Offset c, double r) {
    final mouth = (math.sin(t * 6 * math.pi).abs()) * 0.55 + 0.08;
    final pacCenter = Offset(c.dx + r * 0.32, c.dy);
    final pacR = r * 0.36;
    canvas.drawArc(
      Rect.fromCircle(center: pacCenter, radius: pacR),
      math.pi + mouth,
      2 * math.pi - mouth * 2,
      true,
      Paint()..color = const Color(0xFFFACC15),
    );
    const dotColors = [Color(0xFFF472B6), Color(0xFF93C5FD), Color(0xFFFB7185)];
    for (int i = 0; i < 3; i++) {
      final prog = (t * 2 + i / 3.0) % 1.0;
      final x = c.dx - r * 0.85 + prog * (r * 1.1);
      final alpha = (1.0 - prog).clamp(0.2, 1.0);
      canvas.drawCircle(
        Offset(x, c.dy),
        r * 0.11,
        Paint()..color = dotColors[i].withValues(alpha: alpha),
      );
    }
  }

  void _paintThreeDots(Canvas canvas, Offset c, double r) {
    const colors = [Color(0xFFEF4444), Color(0xFFFACC15), Color(0xFF60A5FA)];
    final orbitR = r * 0.42;
    for (int i = 0; i < 3; i++) {
      final angle = t * 2 * math.pi + i * (2 * math.pi / 3);
      final pos = Offset(
        c.dx + math.cos(angle) * orbitR,
        c.dy + math.sin(angle) * orbitR,
      );
      canvas.drawCircle(pos, r * 0.2, Paint()..color = colors[i]);
    }
  }

  void _paintFourDots(Canvas canvas, Offset c, double r) {
    const colors = [
      Color(0xFFF43F5E),
      Color(0xFFFACC15),
      Color(0xFF34D399),
      Color(0xFF60A5FA),
    ];
    final spread = (math.sin(t * 2 * math.pi) + 1) / 2;
    final rot = t * 2 * math.pi;
    for (int i = 0; i < 4; i++) {
      final a = rot + i * (math.pi / 2);
      final dist = r * (0.24 + 0.32 * spread);
      final pos = Offset(c.dx + math.cos(a) * dist, c.dy + math.sin(a) * dist);
      canvas.drawCircle(pos, r * 0.15, Paint()..color = colors[i]);
    }
  }

  void _paintSolarOrbit(Canvas canvas, Offset c, double r) {
    final pulse = 0.88 + 0.18 * math.sin(t * 2 * math.pi);
    final sunColor = Color.lerp(
      const Color(0xFFFACC15),
      const Color(0xFFA855F7),
      (math.sin(t * 2 * math.pi) + 1) / 2,
    )!;
    canvas.drawCircle(c, r * 0.34 * pulse, Paint()..color = sunColor);

    const moonColors = [Color(0xFFF43F5E), Color(0xFF60A5FA), Color(0xFF34D399)];
    for (int i = 0; i < 3; i++) {
      final a = t * 2 * math.pi * (i == 0 ? 1 : (i == 1 ? -1.5 : 2)) + i * 2.1;
      final rad = r * (0.62 + i * 0.12);
      final pos = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
      canvas.drawCircle(pos, r * 0.1, Paint()..color = moonColors[i]);
    }
  }

  @override
  bool shouldRepaint(covariant _VeloxLoaderPainter old) =>
      old.t != t || old.style != style;
}

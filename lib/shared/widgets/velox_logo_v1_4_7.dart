import 'package:material_ui/material_ui.dart';

/// Edge-to-edge Velox app icon using `foregroundDecoration` border over
/// `ClipRRect` so the rounded artwork never leaves subpixel corner gaps.
class VeloxLogoV147 extends StatelessWidget {
  const VeloxLogoV147({
    super.key,
    required this.size,
    this.borderRadius,
    this.showBorder = false,
  });

  final double size;
  final double? borderRadius;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? (size * 0.26);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6D72F5).withValues(alpha: 0.28),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      foregroundDecoration: showBorder
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 1.0,
              ),
            )
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          'assets/images/velox_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}

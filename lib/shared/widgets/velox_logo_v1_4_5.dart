import 'package:material_ui/material_ui.dart';

/// Reusable Velox app icon backed by `assets/images/velox_logo.png` so
/// launcher, splash, update dialog, welcome screen, and TV rail stay consistent.
class VeloxLogoV145 extends StatelessWidget {
  const VeloxLogoV145({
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
        border: showBorder
            ? Border.all(
                color: const Color(0xFF6D72F5).withValues(alpha: 0.55),
                width: 1.5,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6D72F5).withValues(alpha: 0.28),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/velox_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

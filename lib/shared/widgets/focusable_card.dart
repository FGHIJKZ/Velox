import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';

/// Tactile card with press scale-down bounce (Yamby-style) + Android TV D-Pad focus ring.
class FocusableCard extends StatefulWidget {
  const FocusableCard({
    super.key,
    required this.child,
    required this.onTap,
    this.borderRadius = 14,
    this.autofocus = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final double borderRadius;
  final bool autofocus;

  @override
  State<FocusableCard> createState() => _FocusableCardState();
}

class _FocusableCardState extends State<FocusableCard> {
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scale = _pressed ? 0.95 : (_focused ? 1.04 : 1.0);
    return AnimatedScale(
      scale: scale,
      duration: Duration(milliseconds: _pressed ? 90 : 150),
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          autofocus: widget.autofocus,
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onFocusChange: (f) => setState(() => _focused = f),
          splashColor: VeloxColors.accent.withValues(alpha: 0.18),
          highlightColor: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: _focused ? VeloxColors.focusRing : Colors.transparent,
                width: _focused ? 2.5 : 0,
              ),
              boxShadow: _focused
                  ? [
                      BoxShadow(
                        color: VeloxColors.accent.withValues(alpha: 0.4),
                        blurRadius: 16,
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                (widget.borderRadius - (_focused ? 2 : 0)).clamp(0, 99),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

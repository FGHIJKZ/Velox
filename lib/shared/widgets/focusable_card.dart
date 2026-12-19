import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v7.dart';

/// Tactile card with spring press bounce + haptic click + edge glow + TV D-Pad focus ring.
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
    final scale = _pressed ? 0.96 : (_focused ? 1.04 : 1.0);
    return AnimatedScale(
      scale: scale,
      duration: Duration(milliseconds: _pressed ? 95 : 180),
      curve: _pressed ? Curves.easeOutQuad : Curves.easeOutBack,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          autofocus: widget.autofocus,
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onTap();
          },
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onFocusChange: (f) => setState(() => _focused = f),
          splashColor: VeloxColors.accent.withValues(alpha: 0.22),
          highlightColor: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            foregroundDecoration: (_focused || _pressed)
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    border: Border.all(
                      color: _focused
                          ? VeloxColors.focusRing
                          : VeloxColors.accent.withValues(alpha: 0.7),
                      width: _focused ? 2.5 : 1.5,
                    ),
                  )
                : null,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.borderRadius),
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
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

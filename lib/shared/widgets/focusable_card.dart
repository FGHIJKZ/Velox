import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_v1_6_5.dart';

/// Tactile card with 0ms Listener response + underdamped SpringSimulation Bounce
/// (dips to 0.91x on touch, rebounds past 1.0 to ~1.04x -> 1.0 on release),
/// plus optional Long-Press callback and TV D-Pad focus ring.
class FocusableCard extends StatefulWidget {
  const FocusableCard({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.borderRadius = 14,
    this.autofocus = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final double borderRadius;
  final bool autofocus;

  @override
  State<FocusableCard> createState() => _FocusableCardState();
}

class _FocusableCardState extends State<FocusableCard>
    with SingleTickerProviderStateMixin {
  static const _springPress = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 22.0,
  );
  static const _springRelease = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 13.5,
  );

  late final AnimationController _scaleCtrl;
  Timer? _minDipTimer;
  DateTime? _pressDownAt;
  bool _focused = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _scaleCtrl = AnimationController.unbounded(vsync: this, value: 1.0);
  }

  @override
  void dispose() {
    _minDipTimer?.cancel();
    _scaleCtrl.dispose();
    super.dispose();
  }

  void _animateSpring(double target, SpringDescription spring) {
    final sim = SpringSimulation(
      spring,
      _scaleCtrl.value,
      target,
      _scaleCtrl.velocity,
    );
    _scaleCtrl.animateWith(sim);
  }

  void _handlePointerDown(PointerDownEvent _) {
    _minDipTimer?.cancel();
    _pressDownAt = DateTime.now();
    if (!_pressed) setState(() => _pressed = true);
    _animateSpring(0.91, _springPress);
  }

  void _handlePointerRelease() {
    if (!_pressed) return;
    final elapsedMs = _pressDownAt == null
        ? 90
        : DateTime.now().difference(_pressDownAt!).inMilliseconds;
    final waitMs = (85 - elapsedMs).clamp(0, 85);
    _minDipTimer?.cancel();
    if (waitMs > 0) {
      _minDipTimer = Timer(Duration(milliseconds: waitMs), _releaseBounce);
    } else {
      _releaseBounce();
    }
  }

  void _releaseBounce() {
    if (!mounted) return;
    setState(() => _pressed = false);
    _animateSpring(_focused ? 1.04 : 1.0, _springRelease);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerUp: (_) => _handlePointerRelease(),
      onPointerCancel: (_) => _handlePointerRelease(),
      child: AnimatedBuilder(
        animation: _scaleCtrl,
        builder: (context, child) => Transform.scale(
          scale: _scaleCtrl.value.clamp(0.84, 1.12),
          child: child,
        ),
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
            onLongPress: widget.onLongPress == null
                ? null
                : () {
                    HapticFeedback.mediumImpact();
                    widget.onLongPress!();
                  },
            onFocusChange: (f) {
              setState(() => _focused = f);
              if (!_pressed) {
                _animateSpring(f ? 1.04 : 1.0, _springRelease);
              }
            },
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
                            : VeloxColors.accent.withValues(alpha: 0.65),
                        width: _focused ? 2.5 : 1.4,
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
      ),
    );
  }
}

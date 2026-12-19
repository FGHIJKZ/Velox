import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Instant 0ms physics Spring Bounce wrapper for buttons, chips, pills, and nav items.
class TactilePress extends StatefulWidget {
  const TactilePress({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scaleDown = 0.91,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scaleDown;
  final bool haptic;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress>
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
  bool _down = false;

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

  void _onDown(PointerDownEvent _) {
    if (widget.onTap == null && widget.onLongPress == null) return;
    _minDipTimer?.cancel();
    _pressDownAt = DateTime.now();
    _down = true;
    _animateSpring(widget.scaleDown, _springPress);
  }

  void _onRelease() {
    if (!_down) return;
    _down = false;
    final elapsedMs = _pressDownAt == null
        ? 85
        : DateTime.now().difference(_pressDownAt!).inMilliseconds;
    final waitMs = (80 - elapsedMs).clamp(0, 80);
    _minDipTimer?.cancel();
    if (waitMs > 0) {
      _minDipTimer = Timer(Duration(milliseconds: waitMs), () {
        if (mounted) _animateSpring(1.0, _springRelease);
      });
    } else {
      _animateSpring(1.0, _springRelease);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onDown,
      onPointerUp: (_) => _onRelease(),
      onPointerCancel: (_) => _onRelease(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        child: AnimatedBuilder(
          animation: _scaleCtrl,
          builder: (context, child) => Transform.scale(
            scale: _scaleCtrl.value.clamp(0.84, 1.12),
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

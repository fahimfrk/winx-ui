import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Authentic Windows Phone 8.1 perspective tilt-on-press effect.
class TiltEffect extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;
  final GestureLongPressEndCallback? onLongPressEnd;
  final VoidCallback? onLongPressCancel;
  final bool enabled;
  final bool flatScale;

  const TiltEffect({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.onLongPressStart,
    this.onLongPressMoveUpdate,
    this.onLongPressEnd,
    this.onLongPressCancel,
    this.enabled = true,
    this.flatScale = false,
  });

  @override
  State<TiltEffect> createState() => _TiltEffectState();
}

class _TiltEffectState extends State<TiltEffect> with SingleTickerProviderStateMixin {
  Offset _pressNorm = Offset.zero;
  bool _pressed = false;

  void _updatePress(Offset localPos, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final nx = ((localPos.dx / size.width) - 0.5) * 2.0;
    final ny = ((localPos.dy / size.height) - 0.5) * 2.0;
    setState(() {
      _pressNorm = Offset(nx.clamp(-1.0, 1.0), ny.clamp(-1.0, 1.0));
      _pressed = true;
    });
  }

  void _release() {
    if (!_pressed) return;
    setState(() {
      _pressed = false;
      _pressNorm = Offset.zero;
    });
  }

  @override
  Widget build(BuildContext context) {
    final activePress = widget.enabled && _pressed;
    final rotX = (activePress && !widget.flatScale) ? -_pressNorm.dy * 0.06 : 0.0;
    final rotY = (activePress && !widget.flatScale) ? _pressNorm.dx * 0.06 : 0.0;
    final scale = activePress ? (widget.flatScale ? 0.95 : 0.965) : 1.0;

    final matrix = Matrix4.identity()
      ..setEntry(3, 2, 0.0012)
      ..rotateX(rotX)
      ..rotateY(rotY)
      ..scale(scale, scale, 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled
          ? (d) {
              final box = context.findRenderObject() as RenderBox?;
              if (box != null) _updatePress(d.localPosition, box.size);
            }
          : null,
      onTapUp: (_) => _release(),
      onTapCancel: _release,
      onTap: widget.onTap,
      onLongPress: widget.onLongPressStart != null
          ? null
          : () {
              _release();
              widget.onLongPress?.call();
            },
      onLongPressStart: widget.onLongPressStart == null
          ? null
          : (d) {
              _release();
              widget.onLongPressStart!(d);
            },
      onLongPressMoveUpdate: widget.onLongPressMoveUpdate,
      onLongPressEnd: widget.onLongPressEnd,
      onLongPressCancel: widget.onLongPressCancel,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOutCubic,
        transform: matrix,
        transformAlignment: Alignment.center,
        child: widget.child,
      ),
    );
  }
}

/// Metro page turn / entrance transition helper.
class MetroPageRoute<T> extends PageRouteBuilder<T> {
  MetroPageRoute({required WidgetBuilder builder})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) => builder(context),
          transitionDuration: const Duration(milliseconds: 240),
          reverseTransitionDuration: const Duration(milliseconds: 200),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.08, 0.0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}

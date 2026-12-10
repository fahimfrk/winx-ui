import 'dart:math' as math;
import 'package:flutter/material.dart';

enum MetroAnimationScheme {
  wp81,
  win10;

  static MetroAnimationScheme fromString(String value) =>
      value == 'win10' ? MetroAnimationScheme.win10 : MetroAnimationScheme.wp81;
}

/// Exposes the active shell transition state so Start screen tiles can perform
/// authentic per-tile staggered 3D turnstile rotations around the left screen edge.
class MetroTurnstileScope extends InheritedWidget {
  final Animation<double> animation;
  final bool isIncoming;
  final bool forward;
  final MetroAnimationScheme scheme;
  final bool enabled;

  const MetroTurnstileScope({
    super.key,
    required this.animation,
    required this.isIncoming,
    required this.forward,
    required this.scheme,
    required this.enabled,
    required super.child,
  });

  static MetroTurnstileScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MetroTurnstileScope>();
  }

  @override
  bool updateShouldNotify(MetroTurnstileScope oldWidget) =>
      oldWidget.animation != animation ||
      oldWidget.isIncoming != isIncoming ||
      oldWidget.forward != forward ||
      oldWidget.scheme != scheme ||
      oldWidget.enabled != enabled;
}

/// GPU-accelerated page & app transition supporting:
/// - Windows Phone 8.1: sequential 3D Turnstile (exit 0..45%, enter 35..100%)
///   with Silverlight PlaneProjection perspective & expo curves.
/// - Windows 10 Mobile: crisp 2D Z-Axis Depth scaling & opacity fades.
class MetroPageTransition extends StatelessWidget {
  final Widget child;
  final bool enabled;
  final MetroAnimationScheme scheme;
  final int durationMs;
  final bool forward;
  final bool inApp;

  const MetroPageTransition({
    super.key,
    required this.child,
    this.enabled = true,
    this.scheme = MetroAnimationScheme.wp81,
    this.durationMs = 420,
    this.forward = true,
    this.inApp = false,
  });

  static const Curve _wp81EnterCurve = Cubic(0.16, 1.0, 0.30, 1.0);
  static const Curve _wp81ExitCurve = Cubic(0.45, 0.0, 0.75, 0.25);
  static const Curve _win10EnterCurve = Cubic(0.16, 1.0, 0.30, 1.0);
  static const Curve _win10ExitCurve = Cubic(0.40, 0.0, 0.80, 0.40);

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      return child;
    }

    final baseMs = inApp ? (durationMs * 0.92).round() : durationMs;
    final effectiveMs =
        scheme == MetroAnimationScheme.win10 ? (baseMs * 1.45).round() : baseMs;
    final duration = Duration(milliseconds: effectiveMs);
    final reverseDuration = Duration(
      milliseconds: scheme == MetroAnimationScheme.win10
          ? effectiveMs
          : (effectiveMs * 0.92).round(),
    );

    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: reverseDuration,
      layoutBuilder: (currentChild, previousChildren) {
        return Stack(
          fit: StackFit.expand,
          children: [
            ...previousChildren,
            if (currentChild != null) currentChild,
          ],
        );
      },
      transitionBuilder: (animChild, animation) {
        final isIncoming = animChild.key == child.key;
        final isHomeSurface = animChild.key == const ValueKey('surface:home');

        final scopedChild = MetroTurnstileScope(
          animation: animation,
          isIncoming: isIncoming,
          forward: forward,
          scheme: scheme,
          enabled: enabled,
          child: IgnorePointer(
            ignoring: !isIncoming,
            child: RepaintBoundary(child: animChild),
          ),
        );

        // In WP 8.1 mode, Start screen tiles animate individually via
        // MetroTurnstileScope around the left screen edge while the wallpaper
        // fades cleanly behind them.
        if (scheme == MetroAnimationScheme.wp81 && isHomeSurface) {
          return AnimatedBuilder(
            animation: animation,
            child: scopedChild,
            builder: (context, builtChild) {
              final raw = animation.value;
              final opacity = isIncoming
                  ? const Interval(0.25, 0.70, curve: Curves.easeOut)
                      .transform(raw)
                  : (1.0 -
                      const Interval(0.45, 0.95, curve: Curves.easeIn)
                          .transform((1.0 - raw).clamp(0.0, 1.0)));
              return FadeTransition(
                opacity: AlwaysStoppedAnimation<double>(opacity.clamp(0.0, 1.0)),
                child: builtChild,
              );
            },
          );
        }

        return AnimatedBuilder(
          animation: animation,
          child: scopedChild,
          builder: (context, builtChild) {
            final raw = animation.value;
            if (scheme == MetroAnimationScheme.wp81) {
              return _buildTurnstile(
                builtChild!,
                raw: raw,
                isIncoming: isIncoming,
              );
            } else {
              return _buildZDepth(
                builtChild!,
                raw: raw,
                isIncoming: isIncoming,
              );
            }
          },
        );
      },
      child: child,
    );
  }

  Widget _buildTurnstile(
    Widget child, {
    required double raw,
    required bool isIncoming,
  }) {
    if (isIncoming) {
      // Enter starts as exit finishes (30% -> 100%) with smooth expo settle.
      final t = const Interval(0.30, 1.0, curve: _wp81EnterCurve).transform(raw);
      if (t <= 0.001) {
        return const SizedBox.shrink();
      }
      // Forward: hinges in from right (+76° -> 0°).
      // Reverse: swings back in from left (-76° -> 0°).
      final maxAngle = 76.0 * math.pi / 180.0;
      final angle = forward ? (1.0 - t) * maxAngle : -(1.0 - t) * maxAngle;
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.0018)
        ..rotateY(angle);
      final opacity = (t * 2.5).clamp(0.0, 1.0);
      return FadeTransition(
        opacity: AlwaysStoppedAnimation<double>(opacity),
        child: Transform(
          alignment: Alignment.centerLeft,
          transform: m,
          child: child,
        ),
      );
    } else {
      // Exit swings out smoothly over the first 55%.
      final exitRaw = (1.0 - raw).clamp(0.0, 1.0);
      final exitT =
          const Interval(0.0, 0.55, curve: _wp81ExitCurve).transform(exitRaw);
      if (exitT >= 0.999) {
        return const SizedBox.shrink();
      }
      // Forward: swings off left edge (0° -> -80°).
      // Reverse: swings out to right (0° -> +80°).
      final maxAngle = 80.0 * math.pi / 180.0;
      final angle = forward ? -exitT * maxAngle : exitT * maxAngle;
      final m = Matrix4.identity()
        ..setEntry(3, 2, 0.0018)
        ..rotateY(angle);
      final opacity = exitT > 0.65
          ? (1.0 - (exitT - 0.65) / 0.35).clamp(0.0, 1.0)
          : 1.0;
      return FadeTransition(
        opacity: AlwaysStoppedAnimation<double>(opacity),
        child: Transform(
          alignment: Alignment.centerLeft,
          transform: m,
          child: child,
        ),
      );
    }
  }

  Widget _buildZDepth(
    Widget child, {
    required double raw,
    required bool isIncoming,
  }) {
    final farScale = inApp ? 0.90 : 0.82;
    final nearScale = inApp ? 1.10 : 1.18;

    if (isIncoming) {
      final enterStart = forward ? 0.20 : 0.15;
      final t = Interval(enterStart, 1.0, curve: _win10EnterCurve).transform(raw);
      if (t <= 0.001) {
        return const SizedBox.shrink();
      }
      final scale = forward
          ? farScale + (1.0 - farScale) * t
          : nearScale - (nearScale - 1.0) * t;
      return FadeTransition(
        opacity: AlwaysStoppedAnimation<double>((t * 1.4).clamp(0.0, 1.0)),
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.center,
          child: child,
        ),
      );
    } else {
      final exitRaw = (1.0 - raw).clamp(0.0, 1.0);
      final exitEnd = forward ? 0.55 : 0.72;
      final exitT =
          Interval(0.0, exitEnd, curve: _win10ExitCurve).transform(exitRaw);
      if (exitT >= 0.999) {
        return const SizedBox.shrink();
      }
      final scale = forward
          ? 1.0 + (nearScale - 1.0) * exitT
          : 1.0 - (1.0 - farScale) * exitT;
      return FadeTransition(
        opacity: AlwaysStoppedAnimation<double>((1.0 - exitT).clamp(0.0, 1.0)),
        child: Transform.scale(
          scale: scale,
          alignment: Alignment.center,
          child: child,
        ),
      );
    }
  }
}

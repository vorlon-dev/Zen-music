// ZenMusic · vorlon-dev
//
// Phone page push, modelled on Mornye's MaterialPhonePageTransitionsBuilder
// (github.com/mornyeapp/Mornye, lib/theme/page_transitions.dart, GPL/LGPL):
// the new page arrives from a third of the width away, fading in with its own
// way in (solid before it lands, so two pages are never read through each
// other for long), and the page it covers moves aside under a light scrim.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const Cubic _kStandard = Cubic(0.2, 0.0, 0.0, 1.0); // M3 "standard" easing

class _ArrivingFade extends Curve {
  const _ArrivingFade();

  /// Fraction of its way in at which the arriving page is fully solid.
  static const double _solidAt = 0.75;

  @override
  double transformInternal(double t) {
    final o = _kStandard.transform(t) / _solidAt;
    return o < 1 ? o : 1;
  }
}

class ZenPhonePageTransitionsBuilder extends PageTransitionsBuilder {
  const ZenPhonePageTransitionsBuilder();

  static const double _enterShift = 0.45;
  static const double _coveredShift = 0.25;
  static const double _scrim = 0.32;
  static const double _arriveTurn = 0.75; // rad, ~43° at the start
  static const double _coveredTurn = -0.35; // rad

  static Matrix4 _perspective() => Matrix4.identity()..setEntry(3, 2, 0.0012);

  static final Animatable<Offset> _slideIn =
      Tween<Offset>(begin: const Offset(_enterShift, 0), end: Offset.zero)
          .chain(CurveTween(curve: _kStandard));
  static final Animatable<double> _solid =
      CurveTween(curve: const _ArrivingFade());
  static final Animatable<Offset> _aside =
      Tween<Offset>(begin: Offset.zero, end: const Offset(-_coveredShift, 0))
          .chain(CurveTween(curve: _kStandard));
  static final Animatable<double> _scrimAlpha =
      Tween<double>(begin: 0, end: _scrim)
          .chain(CurveTween(curve: _kStandard));

  @override
  Duration get transitionDuration => const Duration(milliseconds: 350);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 350);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      build(context, animation, secondaryAnimation, child);

  /// The "Page" push used by every phone route. Public so go_router pages
  /// (CustomTransitionPage) can use the exact same motion.
  static Widget build(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      arriving(context, animation, covered(secondaryAnimation, child));

  /// Layer being covered: cached as one texture (RepaintBoundary) so the GPU
  /// just transforms it each frame instead of re-rasterising rows.
  static Widget covered(Animation<double> secondaryAnimation, Widget child) {
    return AnimatedBuilder(
      animation: secondaryAnimation,
      child: RepaintBoundary(child: child),
      builder: (context, c) {
        if (secondaryAnimation.isDismissed) return c!;
        final t = _kStandard.transform(secondaryAnimation.value);
        return Stack(
          fit: StackFit.passthrough,
          children: [
            Transform(
              alignment: Alignment.centerRight,
              transform: _perspective()..rotateY(t * _coveredTurn),
              child: FractionalTranslation(
                translation: Offset(-_coveredShift * t, 0),
                child: c,
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                    color: Colors.black.withValues(alpha: _scrim * t)),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Layer arriving: page-turn around its left edge on an opaque backing
  /// (translucent themes would otherwise show the covered page through).
  /// Opaque ⇒ no fade / saveLayer needed.
  static Widget arriving(
    BuildContext context,
    Animation<double> animation,
    Widget child,
  ) {
    final theme = Theme.of(context);
    final scaffold = theme.scaffoldBackgroundColor;
    final backing = scaffold.a >= 0.999
        ? scaffold
        : (theme.brightness == Brightness.dark
            ? const Color(0xFF05060A)
            : const Color(0xFFF4F5FB));
    final backed = AnimatedBuilder(
      animation: animation,
      child: RepaintBoundary(child: child),
      builder: (context, c) =>
          animation.isCompleted ? c! : ColoredBox(color: backing, child: c),
    );
    return AnimatedBuilder(
      animation: animation,
      child: backed,
      builder: (context, c) {
        final t = _kStandard.transform(animation.value);
        return Transform(
          alignment: Alignment.centerLeft,
          transform: _perspective()..rotateY((1 - t) * _arriveTurn),
          child: FractionalTranslation(
            translation: Offset((1 - t) * _enterShift, 0),
            child: c,
          ),
        );
      },
    );
  }
}

/// go_router page with the same phone push (use for every pushed route).
CustomTransitionPage<T> zenPhonePage<T>(GoRouterState state, Widget child) =>
    CustomTransitionPage<T>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (context, animation, secondary, child) =>
          (Platform.isAndroid || Platform.isIOS)
              ? ZenPhonePageTransitionsBuilder.build(
                  context, animation, secondary, child)
              : FadeTransition(opacity: animation, child: child),
    );

/// Phones get the Mornye-style push; other platforms keep Material's default.
PageTransitionsTheme zenPageTransitionsTheme() => const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: ZenPhonePageTransitionsBuilder(),
        TargetPlatform.iOS: ZenPhonePageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
      },
    );

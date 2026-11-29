// ZenMusic · vorlon-dev
//
// Phone page push, modelled on Mornye's MaterialPhonePageTransitionsBuilder
// (github.com/mornyeapp/Mornye, lib/theme/page_transitions.dart, GPL/LGPL):
// the new page arrives from a third of the width away, fading in with its own
// way in (solid before it lands, so two pages are never read through each
// other for long), and the page it covers moves aside under a light scrim.

import 'package:flutter/material.dart';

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
  ) {
    // This page as the one being covered by a newer page.
    final covered = AnimatedBuilder(
      animation: secondaryAnimation,
      child: child,
      builder: (context, c) {
        if (secondaryAnimation.isDismissed) return c!;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            AnimatedBuilder(
              animation: secondaryAnimation,
              child: c,
              builder: (context, cc) {
                final t = _kStandard.transform(secondaryAnimation.value);
                return Transform(
                  alignment: Alignment.centerRight,
                  transform: _perspective()
                    ..rotateY(t * _coveredTurn),
                  child: FractionalTranslation(
                    translation: Offset(-_coveredShift * t, 0),
                    child: cc,
                  ),
                );
              },
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Colors.black.withValues(
                      alpha: _scrimAlpha.evaluate(secondaryAnimation)),
                ),
              ),
            ),
          ],
        );
      },
    );
    // Translucent themes (Liquid) paint pages on a see-through scaffold, so
    // the page being covered would show through the arriving one. Back the
    // arriving page with an opaque colour while it moves; once it has landed
    // the backing is dropped and the themed backdrop shows again.
    final scaffold = Theme.of(context).scaffoldBackgroundColor;
    final backing = scaffold.a >= 0.999
        ? scaffold
        : (Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF05060A)
            : const Color(0xFFF4F5FB));
    final backed = AnimatedBuilder(
      animation: animation,
      child: covered,
      builder: (context, c) => animation.isCompleted
          ? c!
          : ColoredBox(color: backing, child: c),
    );
    // This page arriving.
    // "Page" effect: the new page swings in around its left edge with
    // perspective, like a page being turned, while fading to solid.
    return AnimatedBuilder(
      animation: animation,
      child: FadeTransition(
        opacity: animation.drive(_solid),
        child: RepaintBoundary(child: backed),
      ),
      builder: (context, c) {
        final t = _kStandard.transform(animation.value);
        return Transform(
          alignment: Alignment.centerLeft,
          transform: _perspective()
            ..rotateY((1 - t) * _arriveTurn),
          child: FractionalTranslation(
            translation: Offset((1 - t) * _enterShift, 0),
            child: c,
          ),
        );
      },
    );
  }
}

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

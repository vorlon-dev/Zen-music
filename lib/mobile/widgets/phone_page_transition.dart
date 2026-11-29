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

  static const double _enterShift = 1 / 3;
  static const double _coveredShift = 0.25;
  static const double _scrim = 0.32;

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
            SlideTransition(
              position: secondaryAnimation.drive(_aside),
              child: c,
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
    // This page arriving.
    return SlideTransition(
      position: animation.drive(_slideIn),
      child: FadeTransition(
        opacity: animation.drive(_solid),
        child: RepaintBoundary(child: covered),
      ),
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

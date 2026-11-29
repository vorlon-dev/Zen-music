// ZenMusic · vorlon-dev
//
// "Steady start" ticks — the idea comes from Mornye's SteadyStartTicks
// (github.com/mornyeapp/Mornye, lib/theme/app_motion.dart, GPL/LGPL).
//
// A page's first frames are its heaviest (mounting the player, decoding the
// artwork). A normal ticker counts the time those frames took, so the next
// frame shows the animation already well under way — the visible "jump" at
// the start of a transition. This ticker leaves that time out: a late frame
// among a run's first few counts as ONE frame, so the animation starts late
// but plays whole.

import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

class SteadyStartTicks implements TickerProvider {
  const SteadyStartTicks(this.vsync);

  final TickerProvider vsync;

  /// A frame is late when it brings more than this many frames at once.
  static const double _late = 2.5;

  /// Only this many frames of a run can be late; slower frames after them are
  /// simply the device's pace.
  static const int _first = 3;

  static Duration get _frame {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    final rate = views.isEmpty ? 0.0 : views.first.display.refreshRate;
    return Duration(microseconds: (1e6 / (rate > 0 ? rate : 60)).round());
  }

  @override
  Ticker createTicker(TickerCallback onTick) {
    var last = Duration.zero;
    var leftOut = Duration.zero;
    var frames = 0;
    return vsync.createTicker((elapsed) {
      // A run that starts again counts from zero.
      if (elapsed < last) {
        last = Duration.zero;
        leftOut = Duration.zero;
        frames = 0;
      }
      final frame = _frame;
      final step = elapsed - last;
      last = elapsed;
      if (step > Duration.zero) frames++;
      if (frames <= _first && step > frame * _late) leftOut += step - frame;
      onTick(elapsed - leftOut);
    });
  }
}

/// A route whose transition waits out its own slow first frames.
mixin SteadyStartRoute<T> on TransitionRoute<T> {
  @override
  AnimationController createAnimationController() => AnimationController(
        duration: transitionDuration,
        reverseDuration: reverseTransitionDuration,
        debugLabel: debugLabel,
        vsync: SteadyStartTicks(navigator!),
      );
}

// ZenMusic · vorlon-dev
//
// Builds a heavy page only once its route has finished sliding in. The first
// frames of a push are then trivial, so the slide stays at full frame rate
// instead of stalling while dozens of rows (and their blurs) are created.

import 'dart:io';

import 'package:flutter/material.dart';

class DeferUntilSettled extends StatefulWidget {
  const DeferUntilSettled({super.key, required this.builder});

  final WidgetBuilder builder;

  @override
  State<DeferUntilSettled> createState() => _DeferUntilSettledState();
}

class _DeferUntilSettledState extends State<DeferUntilSettled> {
  Animation<double>? _anim;
  bool _ready = !(Platform.isAndroid || Platform.isIOS);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready || _anim != null) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.isCompleted) {
      _ready = true;
      return;
    }
    _anim = a..addStatusListener(_onStatus);
  }

  void _onStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed && mounted) {
      _anim?.removeStatusListener(_onStatus);
      setState(() => _ready = true);
    }
  }

  @override
  void dispose() {
    _anim?.removeStatusListener(_onStatus);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.expand();
    final built = widget.builder(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      builder: (_, v, c) => Opacity(opacity: v, child: c),
      child: built,
    );
  }
}


/// For pages that are NOT a pushed route (the Settings tab lives in the shell
/// and is switched with its own transition): shows nothing for the first
/// [delay] after it is first built, then builds the real page once. Later
/// visits are instant because the tab keeps its state.
class DeferFirstBuild extends StatefulWidget {
  const DeferFirstBuild(
      {super.key,
      this.delay = const Duration(milliseconds: 360),
      required this.builder});

  final Duration delay;
  final WidgetBuilder builder;

  @override
  State<DeferFirstBuild> createState() => _DeferFirstBuildState();
}

class _DeferFirstBuildState extends State<DeferFirstBuild> {
  bool _ready = !(Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      Future<void>.delayed(widget.delay, () {
        if (mounted) setState(() => _ready = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.expand();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      builder: (_, v, c) => Opacity(opacity: v, child: c),
      child: widget.builder(context),
    );
  }
}

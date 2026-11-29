// ZenMusic · vorlon-dev
// Material 3 "cookie" artwork that spins while music plays.
// Put in: lib/desktop/screens/player/widgets/cookie_artwork.dart

import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:zenmusic/desktop/core/widgets/square_artwork.dart';
import 'package:zenmusic/desktop/services/media_player.dart';

/// Scalloped artwork (M3 cookie shape).
///
/// * The cover is clipped once and cached as its own layer, so the spin only
///   rotates that layer on the GPU — no per-frame clipping or image work.
/// * It spins while playing/loading, freezes on pause (keeps its angle),
///   and stays still if the system has animations turned off.
class CookieArtwork extends StatelessWidget {
  const CookieArtwork({
    super.key,
    required this.song,
    required this.size,
    required this.tint,
    required this.buttonState,
    this.onImageReady,
    this.showHeart = false,
    this.lobes = 9,
    this.depth = 0.075,
    this.secondsPerTurn = 30,
  });

  final MediaItem song;
  final double size;
  final Color tint;
  final ValueListenable<ButtonState> buttonState;
  final Future<void> Function(ImageProvider image)? onImageReady;

  /// Double-tap heart burst.
  final bool showHeart;

  /// Number of scallops (9 = Material "Cookie9Sided").
  final int lobes;

  /// Scallop depth, 0.05 (subtle) … 0.10 (deep).
  final double depth;

  final int secondsPerTurn;

  @override
  Widget build(BuildContext context) {
    final art = ClipPath(
      clipper: _CookieClipper(lobes: lobes, depth: depth),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.square(
        dimension: size,
        child: SquareArtwork(
          key: ValueKey(song.id),
          song: song.extras ?? {'videoId': song.id, 'title': song.title},
          borderRadius: 0,
          onImageReady: onImageReady,
        ),
      ),
    );

    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft cover-colour glow behind the shape (never rotates).
          RepaintBoundary(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              width: size * 0.8,
              height: size * 0.8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: tint.withValues(alpha: 0.32),
                    blurRadius: 44,
                    spreadRadius: -6,
                    offset: const Offset(0, 22),
                  ),
                ],
              ),
            ),
          ),
          ValueListenableBuilder<ButtonState>(
            valueListenable: buttonState,
            child: art, // built once, reused every state change
            builder: (context, state, child) => _Spinner(
              spinning:
                  state == ButtonState.playing || state == ButtonState.loading,
              duration: Duration(seconds: secondsPerTurn),
              child: child!,
            ),
          ),
          // Double-tap heart burst (stays upright).
          IgnorePointer(
            child: AnimatedScale(
              scale: showHeart ? 1.0 : 0.4,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              child: AnimatedOpacity(
                opacity: showHeart ? 1 : 0,
                duration: const Duration(milliseconds: 220),
                child: Icon(
                  Icons.favorite_rounded,
                  size: min(size * 0.34, 120),
                  color: Colors.white,
                  shadows: const [Shadow(color: Colors.black54, blurRadius: 24)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _Spinner extends StatefulWidget {
  const _Spinner({
    required this.spinning,
    required this.duration,
    required this.child,
  });

  final bool spinning;
  final Duration duration;
  final Widget child;

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Spinner old) {
    super.didUpdateWidget(old);
    if (old.duration != widget.duration) _c.duration = widget.duration;
    _sync();
  }

  void _sync() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final should = widget.spinning && !reduce;
    if (should && !_c.isAnimating) {
      _c.repeat(); // continues from the current angle
    } else if (!should && _c.isAnimating) {
      _c.stop(); // freezes at the current angle
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary: the clipped cover is rasterised once; rotation only
    // transforms the cached layer.
    return RotationTransition(
      turns: _c,
      child: RepaintBoundary(child: widget.child),
    );
  }
}

/// Polar "flower" curve: r(θ) = R · (1 + depth · cos(lobes · θ)),
/// scaled so the tips touch the edge of the box. Computed only once.
class _CookieClipper extends CustomClipper<Path> {
  const _CookieClipper({required this.lobes, required this.depth});

  final int lobes;
  final double depth;

  @override
  Path getClip(Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final base = (min(size.width, size.height) / 2) / (1 + depth);
    const steps = 360;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = 2 * pi * i / steps;
      final r = base * (1 + depth * cos(lobes * t));
      final p = Offset(c.dx + r * cos(t - pi / 2), c.dy + r * sin(t - pi / 2));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldReclip(_CookieClipper old) =>
      old.lobes != lobes || old.depth != depth;
}

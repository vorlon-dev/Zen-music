// ZenMusic · vorlon-dev
//
// Bottom chrome + player in ONE component (phones only, solid surfaces — no
// glass, no blur).
//
//   • Expanded (page at top / scrolling up):
//         ┌──────────── mini player capsule ────────────┐
//         [  Home   Discover   Library  ]  (Search)
//   • Collapsed (scrolling down):
//         (Home)  [ mini player capsule ]  (Search)
//         … where the player's collapsed circle is now a spinning
//         Material 3 "cookie" (scalloped) artwork disc.
//
// The capsule is not a separate widget that dissolves into the player: it is
// the collapsed state of the player sheet. One rectangle goes from the
// capsule's rect to the full screen with the sheet value, the player page
// sits inside that rectangle anchored to its top, and the capsule's content
// is drawn on the same surface and fades out over the first part of the
// travel. Opening, dragging and closing are therefore the same motion.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:just_audio_background/just_audio_background.dart'
    show MediaItem;

import 'package:zenmusic/desktop/services/media_player.dart';

const double kChromeCircle = 56;
const double kChromeNavHeight = 64;
const double kChromeSide = 14;
const double kChromeGap = 8;
const double kChromeBottom = 10;

/// Rect of the mini player capsule for chrome expansion [c] (0 collapsed,
/// 1 expanded) on a screen of [size] with bottom safe inset [inset].
Rect zenCapsuleRect(Size size, double inset, double c) {
  final b = inset + kChromeBottom;
  // Collapsed: the player is a circle on the right, opposite the nav circle.
  final collapsed = Rect.fromLTRB(
    size.width - kChromeSide - kChromeCircle,
    size.height - b - kChromeCircle,
    size.width - kChromeSide,
    size.height - b,
  );
  final expanded = Rect.fromLTRB(
    kChromeSide,
    size.height - b - kChromeNavHeight - kChromeGap - 64,
    size.width - kChromeSide,
    size.height - b - kChromeNavHeight - kChromeGap,
  );
  return Rect.lerp(collapsed, expanded, c)!;
}

/// Bottom padding the page body should reserve for the chrome.
double zenChromeReserve(double inset, bool hasSong) =>
    inset + kChromeBottom + kChromeNavHeight + (hasSong ? 64 + kChromeGap : 0) + 12;

class ZenNavEntry {
  const ZenNavEntry(this.branch, this.label, this.icon, this.activeIcon);
  final int branch;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Tab row + circles. [c] is the chrome expansion (1 = labelled tab pill).
class ZenNavLayer extends StatelessWidget {
  const ZenNavLayer({
    super.key,
    required this.size,
    required this.inset,
    required this.c,
    required this.currentBranch,
    required this.entries,
    required this.onSelect,
    required this.onExpand,
  });

  final Size size;
  final double inset;
  final double c;
  final int currentBranch;
  final List<ZenNavEntry> entries; // Home, Search, Library
  final ValueChanged<int> onSelect;

  /// Tapping the collapsed circle brings the full tab pill back.
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = inset + kChromeBottom;
    final bar = cs.surfaceContainerHigh;
    final selBg = cs.surfaceContainerHighest;

    Widget circle(IconData icon, bool selected, VoidCallback onTap) => Material(
      color: selected ? selBg : bar,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: kChromeCircle,
          height: kChromeCircle,
          child: Icon(icon, size: 26, color: cs.onSurface),
        ),
      ),
    );

    final current = entries.firstWhere((e) => e.branch == currentBranch,
        orElse: () => entries.first);
    return Stack(
      children: [
        // Expanded: labelled tab pill.
        if (c > 0.01)
          Positioned(
            left: kChromeSide,
            right: kChromeSide,
            bottom: b,
            height: kChromeNavHeight,
            child: IgnorePointer(
              ignoring: c < 0.6,
              child: Opacity(
                opacity: c,
                child: Transform.translate(
                  offset: Offset(0, (1 - c) * 14),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: bar,
                      borderRadius: BorderRadius.circular(32),
                    ),
                    child: Row(
                      children: [
                        for (final e in entries)
                          Expanded(
                            child: _Tab(
                              entry: e,
                              selected: currentBranch == e.branch,
                              onTap: () => onSelect(e.branch),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        // Collapsed: ONE circle for the whole nav group (shows the current tab).
        if (c < 0.99)
          Positioned(
            left: kChromeSide,
            bottom: b,
            child: IgnorePointer(
              ignoring: c > 0.4,
              child: Opacity(
                opacity: 1 - c,
                child: circle(
                  current.activeIcon,
                  false,
                  onExpand,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.entry, required this.selected, required this.onTap});
  final ZenNavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected ? cs.surfaceContainerHighest : Colors.transparent,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? entry.activeIcon : entry.icon,
                  size: 22,
                  color: selected ? cs.onSurface : cs.onSurfaceVariant),
              const SizedBox(height: 2),
              Text(
                entry.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.onSurface : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The collapsed player: Material 3 "cookie" (scalloped) artwork that spins
/// while music plays and freezes on pause. The cover is clipped once and
/// cached as its own layer, so the spin is only a GPU rotation.
class ZenCookieDisc extends StatelessWidget {
  const ZenCookieDisc({
    super.key,
    required this.song,
    required this.size,
    this.secondsPerTurn = 24,
  });

  final MediaItem song;
  final double size;
  final int secondsPerTurn;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mp = GetIt.I<MediaPlayer>();
    final art = zenArtUrl(song);

    final disc = ClipPath(
      clipper: const _ZenCookieClipper(lobes: 9, depth: 0.075),
      clipBehavior: Clip.antiAlias,
      child: SizedBox.square(
        dimension: size,
        child: art == null
            ? ColoredBox(color: cs.surfaceContainerHighest)
            : Image.network(
          art,
          fit: BoxFit.cover,
          cacheWidth: 168,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) =>
              ColoredBox(color: cs.surfaceContainerHighest),
        ),
      ),
    );

    return ValueListenableBuilder<ButtonState>(
      valueListenable: mp.buttonState,
      child: disc, // built once, reused on every play/pause change
      builder: (context, st, child) => _ZenSpinner(
        spinning: st == ButtonState.playing || st == ButtonState.loading,
        duration: Duration(seconds: secondsPerTurn),
        child: child!,
      ),
    );
  }
}

/// Spins its child while [spinning]; freezes at the current angle otherwise.
/// The child is rasterised once (RepaintBoundary), so the spin is a cheap
/// GPU rotation. Stays still if the system has animations turned off.
class _ZenSpinner extends StatefulWidget {
  const _ZenSpinner({
    required this.spinning,
    required this.duration,
    required this.child,
  });

  final bool spinning;
  final Duration duration;
  final Widget child;

  @override
  State<_ZenSpinner> createState() => _ZenSpinnerState();
}

class _ZenSpinnerState extends State<_ZenSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
  AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_ZenSpinner old) {
    super.didUpdateWidget(old);
    if (old.duration != widget.duration) _c.duration = widget.duration;
    _sync();
  }

  void _sync() {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final should = widget.spinning && !reduce;
    if (should && !_c.isAnimating) {
      _c.repeat();
    } else if (!should && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _c,
    child: RepaintBoundary(child: widget.child),
  );
}

/// Material 3 "cookie": r(θ) = R · (1 + depth · cos(lobes · θ)).
class _ZenCookieClipper extends CustomClipper<Path> {
  const _ZenCookieClipper({required this.lobes, required this.depth});

  final int lobes;
  final double depth;

  @override
  Path getClip(Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final base = (math.min(size.width, size.height) / 2) / (1 + depth);
    const steps = 360;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = 2 * math.pi * i / steps;
      final r = base * (1 + depth * math.cos(lobes * t));
      final p = Offset(
          c.dx + r * math.cos(t - math.pi / 2),
          c.dy + r * math.sin(t - math.pi / 2));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldReclip(_ZenCookieClipper old) =>
      old.lobes != lobes || old.depth != depth;
}

/// The capsule's content: artwork, title/artist, transport. Drawn on the
/// sheet's own surface, so it needs no background of its own.
///
/// While the sheet is a small circle ([width] ≈ 56) it shows the spinning
/// [ZenCookieDisc] instead; the capsule row cross-fades in as it widens.
class ZenMiniBar extends StatelessWidget {
  const ZenMiniBar({
    super.key,
    required this.song,
    required this.width,
    required this.onTap,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
  });

  final MediaItem song;
  final double width;
  final VoidCallback onTap;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final GestureDragCancelCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mp = GetIt.I<MediaPlayer>();
    final art = zenArtUrl(song);
    final h = math.min(64.0, kChromeCircle + (width > 330 ? 8 : 0));
    final showNext = width > 300; // text/transport clip away in the circle

    // 0 = collapsed circle, 1 = full capsule.
    final t = ((width - kChromeCircle) / 100).clamp(0.0, 1.0);
    final discSize = math.min(width, h);

    Widget row = Padding(
      padding: EdgeInsets.fromLTRB(6 + 4 * t, 0, 8, 0),
      child: OverflowBox(
        alignment: Alignment.centerLeft,
        minWidth: 0,
        maxWidth: math.max(width, 320),
        child: SizedBox(
          width: math.max(width, 320),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: art == null
                      ? ColoredBox(color: cs.surfaceContainerHighest)
                      : Image.network(art,
                      fit: BoxFit.cover,
                      cacheWidth: 132,
                      errorBuilder: (_, __, ___) =>
                          ColoredBox(color: cs.surfaceContainerHighest)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurface)),
                    if (song.artist != null && song.artist!.isNotEmpty)
                      Text(song.artist!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12.5, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              ValueListenableBuilder<ButtonState>(
                valueListenable: mp.buttonState,
                builder: (context, st, _) => IconButton(
                  onPressed: mp.togglePlayPause,
                  icon: st == ButtonState.loading
                      ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4))
                      : Icon(
                      st == ButtonState.playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      size: 30),
                  color: cs.onSurface,
                ),
              ),
              if (showNext)
                IconButton(
                  onPressed: mp.skipNext,
                  icon: const Icon(Icons.skip_next_rounded, size: 28),
                  color: cs.onSurface,
                ),
            ],
          ),
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onVerticalDragUpdate: onDragUpdate,
      onVerticalDragEnd: onDragEnd,
      onVerticalDragCancel: onDragCancel,
      child: SizedBox(
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Collapsed circle -> spinning cookie.
            if (t < 0.99)
              Opacity(
                opacity: 1 - t,
                child: Center(
                  child: ZenCookieDisc(song: song, size: discSize),
                ),
              ),
            // Capsule row fades in as the sheet widens.
            if (t > 0.01) (t >= 0.99 ? row : Opacity(opacity: t, child: row)),
          ],
        ),
      ),
    );
  }
}


/// Artwork URL of [s] (cover first, then the largest thumbnail).
String? zenArtUrl(MediaItem s) {
  final u = s.artUri?.toString();
  if (u != null && u.isNotEmpty) return u;
  final t = s.extras?['thumbnails'];
  if (t is List && t.isNotEmpty && t.last is Map) {
    return (t.last as Map)['url']?.toString();
  }
  return null;
}

/// Material 3 style WAVY circular progress, drawn on the circle's border:
/// a wavy track with a brighter wavy arc for the played part. Only this small
/// layer repaints with playback progress.
class ZenWavyRing extends StatelessWidget {
  const ZenWavyRing({super.key, required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    final mp = GetIt.I<MediaPlayer>();
    return RepaintBoundary(
      child: ValueListenableBuilder<ProgressBarState>(
        valueListenable: mp.progressBarState,
        builder: (context, p, _) {
          final total = p.total.inMilliseconds;
          final f = total <= 0
              ? 0.0
              : (p.current.inMilliseconds / total).clamp(0.0, 1.0);
          return CustomPaint(
            painter: _WavyRingPainter(progress: f, color: color),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _WavyRingPainter extends CustomPainter {
  _WavyRingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  static const int _waves = 12;
  static const double _stroke = 3.4;
  static const double _amp = 1.7;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - _stroke - _amp;
    const steps = 180;
    final path = Path();
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final a = -math.pi / 2 + t * 2 * math.pi; // start at 12 o'clock
      final rr = r + _amp * math.sin(t * 2 * math.pi * _waves);
      final pt = Offset(c.dx + rr * math.cos(a), c.dy + rr * math.sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.black.withValues(alpha: 0.40);
    canvas.drawPath(path, track);
    if (progress > 0.002) {
      final metric = path.computeMetrics().first;
      final arc = metric.extractPath(0, metric.length * progress);
      canvas.drawPath(
        arc,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_WavyRingPainter old) =>
      old.progress != progress || old.color != color;
}
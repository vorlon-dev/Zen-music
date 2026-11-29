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
//
// The capsule is not a separate widget that dissolves into the player: it is
// the collapsed state of the player sheet. One rectangle goes from the
// capsule's rect to the full screen with the sheet value, the player page
// sits inside that rectangle anchored to its top, and the capsule's content
// is drawn on the same surface and fades out over the first part of the
// travel. Opening, dragging and closing are therefore the same motion.

import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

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

/// Opaque version of a theme's (possibly translucent) container colour. The
/// Liquid theme's containers are white-with-alpha; forcing an alpha onto them
/// turned the capsule into an opaque white slab.
Color zenSolid(ColorScheme cs) =>
    Color.alphaBlend(cs.surfaceContainerHigh, cs.surface);

/// Apple-style frosted glass: blur of what is behind, a soft tint and a thin
/// bright rim. Used only at rest (never inside animated paths).
class ZenGlass extends StatelessWidget {
  const ZenGlass({super.key, required this.radius, required this.child});
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final br = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: br,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: br,
            color: Colors.white.withValues(alpha: dark ? 0.10 : 0.55),
            border: Border.all(
                color: Colors.white.withValues(alpha: dark ? 0.20 : 0.70),
                width: 1),
          ),
          child: child,
        ),
      ),
    );
  }
}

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
    this.glass = false,
  });

  final Size size;
  final double inset;
  final double c;
  final int currentBranch;
  final List<ZenNavEntry> entries; // Home, Search, Library
  final ValueChanged<int> onSelect;

  /// Tapping the collapsed circle brings the full tab pill back.
  final VoidCallback onExpand;

  /// Liquid theme: frosted glass instead of solid surfaces.
  final bool glass;

  Widget _pill(Color solid, Widget row) => glass
      ? ZenGlass(radius: 32, child: row)
      : DecoratedBox(
          decoration: BoxDecoration(
            color: solid,
            borderRadius: BorderRadius.circular(32),
          ),
          child: row,
        );

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final b = inset + kChromeBottom;
    final bar = zenSolid(cs);
    final selBg = Color.alphaBlend(cs.surfaceContainerHighest, bar);

    Widget circle(IconData icon, bool selected, VoidCallback onTap) {
      final inner = Material(
        color: glass
            ? (selected ? Colors.white.withValues(alpha: 0.14) : Colors.transparent)
            : (selected ? selBg : bar),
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
      return glass ? ZenGlass(radius: kChromeCircle / 2, child: inner) : inner;
    }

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
                  child: _pill(
                    bar,
                    Row(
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

/// The capsule's content: artwork, title/artist, transport. Drawn on the
/// sheet's own surface, so it needs no background of its own.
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onVerticalDragUpdate: onDragUpdate,
      onVerticalDragEnd: onDragEnd,
      onVerticalDragCancel: onDragCancel,
      child: SizedBox(
        height: h,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              6 + 4 * ((width - 56) / 100).clamp(0.0, 1.0), 0, 8, 0),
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
    final m = size.shortestSide;
    final path = zenCookiePath(size, m * 0.4375, m * 0.054);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round
      ..color = Colors.black.withValues(alpha: 0.40);
    canvas.drawPath(path, track);
    if (progress > 0.002) {
      final metric = path.computeMetrics().first; // starts at 12 o'clock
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


/// Material 3 "cookie" outline: [lobes] round bumps around a circle. Starts
/// with a bump at 12 o'clock so progress arcs begin there.
Path zenCookiePath(Size size, double r0, double amp, {int lobes = 8}) {
  final c = size.center(Offset.zero);
  const steps = 240;
  final path = Path();
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final a = -math.pi / 2 + t * 2 * math.pi;
    final r = r0 + amp * math.cos(t * 2 * math.pi * lobes);
    final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
    if (i == 0) {
      path.moveTo(pt.dx, pt.dy);
    } else {
      path.lineTo(pt.dx, pt.dy);
    }
  }
  return path..close();
}

class _CookieClipper extends CustomClipper<Path> {
  const _CookieClipper();
  @override
  Path getClip(Size size) =>
      zenCookiePath(size, size.shortestSide * 0.375, size.shortestSide * 0.054);
  @override
  bool shouldReclip(_CookieClipper old) => false;
}

/// The collapsed player: just the artwork in a plain circle (the capsule's own
/// clip makes it round). No ring, no spin.
class ZenCircleArt extends StatelessWidget {
  const ZenCircleArt({super.key, required this.url, required this.fallback});
  final String? url;
  final Color fallback;

  @override
  Widget build(BuildContext context) {
    return url == null
        ? ColoredBox(color: fallback)
        : Image.network(url!,
            fit: BoxFit.cover,
            cacheWidth: 168,
            errorBuilder: (_, __, ___) => ColoredBox(color: fallback));
  }
}

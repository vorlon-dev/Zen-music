// ZenMusic · vorlon-dev
//
// Apple Music-style full-screen lyrics (phones only): a drifting colour mesh
// from the artwork, compact now-playing header, big bold synced lines and a
// slim transport at the bottom. It reuses SyncedLyricsView, so word-by-word
// timing, tap-to-seek and translation keep working.

import 'dart:async';

import 'package:just_audio_background/just_audio_background.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';

import 'package:zenmusic/desktop/screens/player/synced_lyrics_view.dart';
import 'package:zenmusic/desktop/screens/player/widgets/apple_mesh.dart';
import 'package:zenmusic/desktop/services/lyrics_service.dart';
import 'package:zenmusic/desktop/services/media_player.dart';
import 'package:zenmusic/mobile/widgets/steady_start.dart';

/// Opens the lyrics screen above everything (shell, dock, mini player).
Future<void> showAppleLyrics(BuildContext context) {
  return Navigator.of(context, rootNavigator: true).push(_LyricsRoute());
}

/// Opaque, pure fade + tiny rise on a steady-start controller: the page's
/// heavy first frames (mesh palette, lyric layout) can't make the transition
/// skip, and there is no second moving surface to fight the player below.
class _LyricsRoute extends PageRouteBuilder<void> with SteadyStartRoute<void> {
  _LyricsRoute()
      : super(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 360),
          reverseTransitionDuration: const Duration(milliseconds: 280),
          pageBuilder: (_, __, ___) => const AppleLyricsPage(),
          transitionsBuilder: (_, a, __, child) {
            final t = CurvedAnimation(
                parent: a,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic);
            return FadeTransition(
              opacity: t,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.04), end: Offset.zero)
                    .animate(t),
                child: child,
              ),
            );
          },
        );
}

class AppleLyricsPage extends StatefulWidget {
  const AppleLyricsPage({super.key});

  @override
  State<AppleLyricsPage> createState() => _AppleLyricsPageState();
}

class _AppleLyricsPageState extends State<AppleLyricsPage> {
  final MediaPlayer _mp = GetIt.I<MediaPlayer>();
  final StreamController<Duration> _pos =
      StreamController<Duration>.broadcast();

  bool _ready = false;
  Animation<double>? _routeAnim;

  @override
  void initState() {
    super.initState();
    _mp.progressBarState.addListener(_onProgress);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready || _routeAnim != null) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.isCompleted) {
      _ready = true;
      return;
    }
    _routeAnim = a..addStatusListener(_onRouteStatus);
    // Safety net: never leave the page empty.
    Future.delayed(const Duration(milliseconds: 600), _markReady);
  }

  void _onRouteStatus(AnimationStatus s) {
    if (s == AnimationStatus.completed) _markReady();
  }

  void _markReady() {
    if (!mounted || _ready) return;
    setState(() => _ready = true);
  }

  void _onProgress() {
    if (!_pos.isClosed) _pos.add(_mp.progressBarState.value.current);
  }

  @override
  void dispose() {
    _routeAnim?.removeStatusListener(_onRouteStatus);
    _mp.progressBarState.removeListener(_onProgress);
    _pos.close();
    super.dispose();
  }

  static String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String? _artUrl(MediaItem s) {
    final u = s.artUri?.toString();
    if (u != null && u.isNotEmpty) return u;
    final t = s.extras?['thumbnails'];
    if (t is List && t.isNotEmpty && t.last is Map) {
      return (t.last as Map)['url']?.toString();
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: ValueListenableBuilder<MediaItem?>(
          valueListenable: _mp.currentSongNotifier,
          builder: (context, song, _) {
            if (song == null) {
              return const Center(
                child: Text('Nothing playing',
                    style: TextStyle(color: Colors.white54)),
              );
            }
            final art = _artUrl(song);
            return Stack(
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AppleMeshBackdrop(
                      artKey: song.id,
                      provider: art == null ? null : NetworkImage(art),
                      fallback: const Color(0xFF4A2A52),
                    ),
                  ),
                ),
                // Soft dark veil keeps the white lines readable on any art.
                Positioned.fill(
                  child: ColoredBox(color: Colors.black.withValues(alpha: 0.22)),
                ),
                Column(
                  children: [
                    _header(song, art, mq.padding.top),
                    Expanded(child: _ready ? _lyrics() : const SizedBox.shrink()),
                    _controls(mq.padding.bottom),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _header(MediaItem song, String? art, double top) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top + 12, 12, 6),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 52,
              height: 52,
              child: art == null
                  ? const ColoredBox(color: Colors.white12)
                  : Image.network(art,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                      errorBuilder: (_, __, ___) =>
                          const ColoredBox(color: Colors.white12)),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(song.artist ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.65),
                        fontSize: 15,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.keyboard_arrow_down_rounded,
                  color: Colors.white, size: 24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lyrics() {
    return ValueListenableBuilder<LyricsData?>(
      valueListenable: NowLyricsFeed.instance.data,
      builder: (context, data, _) {
        return ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.white,
              Colors.white,
              Colors.transparent
            ],
            stops: [0.0, 0.08, 0.86, 1.0],
          ).createShader(r),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: SyncedLyricsView(
              lyrics: data,
              loading: data == null,
              positionStream: _pos.stream,
              initialPosition: _mp.progressBarState.value.current,
              onSeek: (d) => _mp.seekTo(d),
              accentColor: Colors.white,
              inactiveColor: Colors.white,
              textScale: 1.12,
            ),
          ),
        );
      },
    );
  }

  Widget _controls(double bottom) {
    return Padding(
      padding: EdgeInsets.fromLTRB(26, 6, 26, bottom + 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<ProgressBarState>(
            valueListenable: _mp.progressBarState,
            builder: (context, p, _) {
              final total = p.total.inMilliseconds.toDouble();
              final cur = p.current.inMilliseconds
                  .toDouble()
                  .clamp(0.0, total <= 0 ? 1.0 : total);
              return Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 0),
                      overlayShape: SliderComponentShape.noOverlay,
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white.withValues(alpha: 0.28),
                    ),
                    child: Slider(
                      value: total <= 0 ? 0 : cur,
                      max: total <= 0 ? 1 : total,
                      onChanged: total <= 0
                          ? null
                          : (v) => _mp.seekTo(Duration(milliseconds: v.round())),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmt(p.current),
                          style: _small),
                      Text('-${_fmt(p.total - p.current)}', style: _small),
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                iconSize: 44,
                color: Colors.white,
                onPressed: _mp.skipPrevious,
                icon: const Icon(Icons.fast_rewind_rounded),
              ),
              const SizedBox(width: 18),
              ValueListenableBuilder<ButtonState>(
                valueListenable: _mp.buttonState,
                builder: (context, st, _) => IconButton(
                  iconSize: 64,
                  color: Colors.white,
                  onPressed: _mp.togglePlayPause,
                  icon: Icon(st == ButtonState.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded),
                ),
              ),
              const SizedBox(width: 18),
              IconButton(
                iconSize: 44,
                color: Colors.white,
                onPressed: _mp.skipNext,
                icon: const Icon(Icons.fast_forward_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static final TextStyle _small = TextStyle(
      color: Colors.white.withValues(alpha: 0.6),
      fontSize: 12,
      fontWeight: FontWeight.w600);
}

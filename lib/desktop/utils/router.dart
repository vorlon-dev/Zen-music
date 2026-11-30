// ZenMusic · vorlon-dev

import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:zenmusic/desktop/screens/artist/artist_page.dart';

import 'package:zenmusic/desktop/screens/home/home_page.dart';
import 'package:zenmusic/desktop/screens/search/search_page.dart';
import 'package:zenmusic/desktop/screens/player/player_page.dart';
import 'package:zenmusic/desktop/screens/browse/browse_page.dart';
import 'package:zenmusic/desktop/screens/chip/chip_page.dart';
import 'package:zenmusic/desktop/screens/video/video_watch_page.dart';
import 'package:zenmusic/desktop/screens/settings/settings_page.dart';
import 'package:zenmusic/desktop/screens/settings/logo_page.dart';
import 'package:zenmusic/desktop/screens/settings/backup_storage/backup_storage_page.dart';
import 'package:zenmusic/desktop/screens/settings/about/about_page.dart';
import 'package:zenmusic/desktop/screens/settings/privacy/privacy_page.dart';
import 'package:zenmusic/desktop/screens/settings/player/player_settings_page.dart';
import 'package:zenmusic/desktop/screens/settings/player/equalizer_page.dart';
import 'package:zenmusic/desktop/screens/settings/services/ytmusic/yt_music_page.dart';
import 'package:zenmusic/desktop/screens/settings/appearance/appearance_page.dart';
import 'package:zenmusic/desktop/screens/library/library_page.dart';
import 'package:zenmusic/desktop/screens/library/favourites/favourites_page.dart';
import 'package:zenmusic/desktop/screens/library/playlist/playlist_details_page.dart';
import 'package:zenmusic/desktop/screens/library/history/history_page.dart';
import 'package:zenmusic/desktop/screens/library/downloads/downloads_page.dart';
import 'package:zenmusic/desktop/screens/library/downloads/downloading/downloading_page.dart';
import 'package:zenmusic/desktop/screens/library/downloads/playlist/download_playlist_page.dart';
import 'package:zenmusic/desktop/screens/library/spotify/spotify_library_page.dart';
import 'package:zenmusic/desktop/screens/library/spotify/spotify_playlist_page.dart';
import 'package:zenmusic/desktop/screens/listen_together/jam_page.dart';
import 'package:zenmusic/desktop/screens/chart/chart_details_page.dart';
import 'package:zenmusic/desktop/services/chart_model.dart';
import 'package:zenmusic/desktop/screens/discover/discover_page.dart';
import 'package:zenmusic/desktop/screens/youtube/yt_search_page.dart';
import 'package:zenmusic/desktop/screens/youtube/yt_channel_page.dart';
import 'package:zenmusic/desktop/screens/youtube/yt_playlist_page.dart';
import 'package:zenmusic/desktop/screens/shell/app_shell.dart';
import 'package:zenmusic/mobile/shell/zen_mobile_shell.dart';
import 'package:zenmusic/mobile/home/echo_home_page.dart';
import 'package:zenmusic/desktop/spotify/spotify_login_page.dart';
import 'package:zenmusic/desktop/utils/expressive_motion.dart';
import 'package:zenmusic/desktop/ytmusic/ytm_login_page.dart';
import 'package:zenmusic/mobile/widgets/defer_until_settled.dart';
import 'package:zenmusic/mobile/widgets/phone_page_transition.dart';


final router = GoRouter(
  initialLocation: '/',
  routes: [
    ShellRoute(
      builder: (context, state, child) => child,
      routes: [
        StatefulShellRoute(
          branches: branches,
          builder: (context, state, navigationShell) =>
          ZenMobileShell.applies()
              ? ZenMobileShell(navigationShell: navigationShell)
              : AppShell(navigationShell: navigationShell),
          navigatorContainerBuilder: (context, navigationShell, children) =>
              MyPageView(
                currentIndex: navigationShell.currentIndex,
                children: children,
                onPageSettled: (i) {
                  if (i != navigationShell.currentIndex) {
                    navigationShell.goBranch(i, initialLocation: false);
                  }
                },
              ),
        ),
        GoRoute(
          path: '/player',
          pageBuilder: (context, state) {
            final videoId = state.extra as String?;
            final mobile = Platform.isAndroid || Platform.isIOS;
            return CustomTransitionPage(
              key: state.pageKey,
              transitionDuration: mobile
                  ? const Duration(milliseconds: 460)
                  : const Duration(milliseconds: 300),
              reverseTransitionDuration: mobile
                  ? const Duration(milliseconds: 380)
                  : const Duration(milliseconds: 300),
              child: PlayerPage(videoId: videoId),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                const begin = Offset(0.0, 1.0);
                const end = Offset.zero;
                if (mobile) {
                  // Expressive spring slide + scale + fade.
                  // NOTE: CurvedAnimation evaluates BOTH curves at the same
                  // parent value t (1→0 while popping), so the reverse
                  // curves below are ordinary ease shapes — no `.flipped`.
                  final curved = CurvedAnimation(
                    parent: animation,
                    curve: const ExpressiveSpring(),
                    // Collapse: fast launch, soft settle — decisive, not
                    // springy (the reverse of the entrance feel).
                    reverseCurve: Curves.easeInCubic,
                  );
                  final slideTween = Tween(begin: begin, end: end);
                  final scaleTween = Tween(begin: 0.85, end: 1.0);
                  final fadeTween = Tween(begin: 0.0, end: 1.0);
                  final fade = CurvedAnimation(
                    parent: animation,
                    // Forward: fully opaque within the first 45% (~200 ms),
                    // like the reference's 180 ms fade.
                    curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
                    // Reverse: hold opaque until late in the pop, then fade.
                    reverseCurve:
                    const Interval(0.0, 0.45, curve: Curves.easeIn),
                  );
                  return SlideTransition(
                    position: curved.drive(slideTween),
                    child: ScaleTransition(
                      scale: curved.drive(scaleTween),
                      // Bottom-anchored: the sheet grows out of the
                      // mini-player corner of the screen.
                      alignment: Alignment.bottomCenter,
                      child: FadeTransition(
                        opacity: fade.drive(fadeTween),
                        child: child,
                      ),
                    ),
                  );
                }
                // Desktop: the historical ease slide (unchanged).
                final curve = Curves.ease;
                final tween = Tween(begin: begin, end: end)
                    .chain(CurveTween(curve: curve));
                return SlideTransition(
                  position: animation.drive(tween),
                  child: child,
                );
              },
            );
          },
        ),
        GoRoute(
          path: '/artist',
          builder: (context, state) {
            final args = state.extra as Map<String, dynamic>? ?? {};
            return ArtistPage(
              name: args['name'] as String? ?? '',
              browseId: args['browseId'] as String?,
            );
          },
        ),
        GoRoute(
          path: '/logo',
          pageBuilder: (context, state) => zenPhonePage(
              state, DeferUntilSettled(builder: (_) => const LogoPage())),
        ),
        GoRoute(
          path: '/browse',
          builder: (context, state) {
            final args = state.extra as Map<String, dynamic>? ?? {};
            return BrowsePage(
              endpoint: args['endpoint'] as Map<String, dynamic> ?? {},
              isMore: args['isMore'] as bool? ?? false,
            );
          },
        ),
        GoRoute(
          path: '/chip',
          builder: (context, state) {
            final args = state.extra as Map<String, dynamic>? ?? {};
            return ChipPage(
              title: args['title'] ?? '',
              endpoint: args['endpoint'] as Map<String, dynamic>? ?? {},
            );
          },
        ),
        GoRoute(
          path: '/listen',
          builder: (context, state) {
            // A pasted invite link (...?code=ABC123) pre-fills the code.
            final code = state.uri.queryParameters['code'];
            return JamPage(initialCode: (code == null || code.isEmpty) ? null : code);
          },
        ),
        GoRoute(
          path: '/spotify-login',
          builder: (context, state) => const SpotifyLoginPage(),
        ),
        GoRoute(
          path: '/ytm-login',
          builder: (context, state) => const YtmLoginPage(),
        ),
        GoRoute(
          path: '/video',
          builder: (context, state) {
            final videoId = state.extra as String? ?? '';
            return VideoWatchPage(videoId: videoId);
          },
        ),
        GoRoute(
          path: '/chart_details',
          builder: (context, state) {
            final chart = state.extra as ChartURL?;
            if (chart == null) {
              return const Scaffold(
                  body: Center(child: Text('Chart not available')));
            }
            return ChartDetailsPage(chart: chart);
          },
        ),
        GoRoute(
          path: '/yt_search',
          builder: (context, state) =>
              YtSearchPage(initialQuery: state.extra as String?),
        ),
        GoRoute(
          path: '/yt_channel',
          builder: (context, state) {
            final extra = state.extra;
            String id = '';
            String? title;
            if (extra is Map) {
              id = (extra['id'] ?? '').toString();
              final t = extra['title'];
              if (t != null) title = t.toString();
            } else if (extra is String) {
              id = extra;
            }
            if (id.isEmpty) {
              return const Scaffold(
                  body: Center(child: Text('Channel not available')));
            }
            return YtChannelPage(channelId: id, title: title);
          },
        ),
        GoRoute(
          path: '/yt_playlist',
          builder: (context, state) {
            final extra = state.extra;
            String id = '';
            String? title;
            if (extra is Map) {
              id = (extra['id'] ?? '').toString();
              final t = extra['title'];
              if (t != null) title = t.toString();
            } else if (extra is String) {
              id = extra;
            }
            if (id.isEmpty) {
              return const Scaffold(
                  body: Center(child: Text('Playlist not available')));
            }
            return YtPlaylistPage(playlistId: id, title: title);
          },
        ),
      ],
    ),
  ],
);

List<StatefulShellBranch> branches = [
  StatefulShellBranch(
    routes: [
      GoRoute(
        path: '/',
        // Mobile gets the Echo-style home page; desktop keeps the
        // historical HomePage untouched.
        builder: (context, state) => ZenMobileShell.applies()
            ? const EchoHomePage()
            : const HomePage(),
      ),
    ],
  ),
  StatefulShellBranch(
    routes: [
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchPage(),
      ),
    ],
  ),
  StatefulShellBranch(
    routes: [
      GoRoute(
        path: '/discover',
        builder: (context, state) => const DiscoverPage(),
      ),
    ],
  ),
  StatefulShellBranch(
    routes: [
      GoRoute(
        path: '/saved',
        builder: (context, state) => const LibraryPage(),
        routes: [
          GoRoute(
            path: 'favourites_page',
            builder: (context, state) => const FavouritesPage(),
          ),
          GoRoute(
            path: 'downloads_page',
            builder: (context, state) => const DownloadsPage(),
            routes: [
              GoRoute(
                path: 'downloading_page',
                builder: (context, state) => const DownloadingPage(),
              ),
              GoRoute(
                path: 'download_playlist_page',
                builder: (context, state) {
                  final args = state.extra as Map<String, dynamic>? ?? {};
                  return DownloadPlaylistPage(
                    playlistId: args['playlistId'] as String? ?? '',
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: 'history_page',
            builder: (context, state) => const HistoryPage(),
          ),
          GoRoute(
            path: 'playlist_details',
            builder: (context, state) {
              final args = state.extra as Map<String, dynamic>? ?? {};
              return PlaylistDetailsPage(
                playlistkey: args['playlistkey'] as String? ?? '',
              );
            },
          ),
          GoRoute(
            path: 'spotify_library',
            builder: (context, state) => const SpotifyLibraryPage(),
          ),
          GoRoute(
            path: 'spotify_playlist',
            builder: (context, state) {
              final args = state.extra as Map<String, dynamic>? ?? {};
              return SpotifyPlaylistPage(
                playlistId: args['playlistId'] as String? ?? '',
                title: args['title'] as String?,
              );
            },
          ),
        ],
      ),
    ],
  ),
  StatefulShellBranch(
    routes: [
      GoRoute(
        path: '/settings',
        builder: (context, state) =>
            DeferFirstBuild(builder: (_) => const SettingsPage()),
        routes: [
          GoRoute(
            path: 'player',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const PlayerSettingsPage())),
          ),
          GoRoute(
            path: 'player/equalizer',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const EqualizerPage())),
          ),
          GoRoute(
            path: 'appearance',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const AppearancePage())),
          ),
          GoRoute(
            path: 'services/ytmusic',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const YTMusicPage())),
          ),
          GoRoute(
            path: 'backup_storage',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const BackupStoragePage())),
          ),
          GoRoute(
            path: 'privacy',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const PrivacyPage())),
          ),
          GoRoute(
            path: 'about',
            pageBuilder: (context, state) => zenPhonePage(
                state, DeferUntilSettled(builder: (_) => const AboutPage())),
          ),
        ],
      ),
    ],
  ),
];

class MyPageView extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;

  final ValueChanged<int>? onPageSettled;

  final bool swipeable;

  MyPageView(
      {super.key,
        required this.currentIndex,
        required this.children,
        this.onPageSettled,
        bool? swipeable})
      : swipeable =
      // Phones no longer swipe between tabs: the dock owns navigation (the
      // swipe used to drag in the hidden Discover/Settings pages).
      swipeable ?? false;

  @override
  MyPageViewViewState createState() => MyPageViewViewState();
}

class MyPageViewViewState extends State<MyPageView>
    with TickerProviderStateMixin {
  final PageController controller = PageController(initialPage: 0);

  // Phones: Mornye's Material fade-through between top-level tabs
  // (github.com/mornyeapp/Mornye, lib/screens/main_shell.dart). The page
  // shown fades out fast (90 ms, accelerate), the tab swaps while nothing is
  // visible, then the new page fades in while growing from 92 % (decelerate).
  // A tap made mid-fade only renames the destination, so quick taps never
  // flash a page in from nothing.
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    value: 1,
  );
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  static const Curve _accelerate = Cubic(0.3, 0.0, 1.0, 1.0);
  static const Curve _decelerate = Cubic(0.0, 0.0, 0.0, 1.0);

  late int _shown = widget.currentIndex;
  bool _leaving = false;

  // Settings (branch 4) is entered/left with the same page-turn as every
  // other settings page. Both layers stay mounted in ONE stable Stack so no
  // branch loses state when the transition starts or ends.
  static const int _settingsIndex = 4;
  late final AnimationController _pg = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    reverseDuration: const Duration(milliseconds: 300),
  )..addStatusListener((st) {
      if ((st == AnimationStatus.completed ||
              st == AnimationStatus.dismissed) &&
          _pgBase != null) {
        setState(() => _pgBase = null);
      }
    });
  int? _pgBase; // the non-settings layer taking part in a page-turn

  bool get _usesFadeThrough =>
      (Platform.isAndroid || Platform.isIOS) && !widget.swipeable;

  double get _opacityNow =>
      math.min(_decelerate.transform(_enter.value), _exit.value);

  @override
  void dispose() {
    _exit.dispose();
    _enter.dispose();
    _pg.dispose();
    controller.dispose();
    super.dispose();
  }

  bool _onScrollNotification(ScrollNotification n) {
    if (!widget.swipeable) return false;
    // ScrollEndNotification fires only when the drag/ballistic motion has
    // fully stopped — the settled moment.
    if (n is ScrollEndNotification && n.metrics.axis == Axis.horizontal) {
      final page = controller.page;
      if (page != null) {
        final target = page.round();
        if (target != widget.currentIndex) {
          widget.onPageSettled?.call(target);
        }
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant MyPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex == widget.currentIndex) return;
    if (!_usesFadeThrough) {
      controller.animateToPage(widget.currentIndex,
          duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
      return;
    }
    final from = oldWidget.currentIndex, to = widget.currentIndex;
    if (from == _settingsIndex || to == _settingsIndex) {
      _leaving = false;
      _exit.value = 1;
      _enter.value = 1;
      setState(() {
        _shown = to;
        _pgBase = to == _settingsIndex ? from : to;
      });
      if (to == _settingsIndex) {
        _pg.forward(from: 0);
      } else {
        _pg.reverse(from: 1);
      }
      return;
    }
    if (_leaving) return; // destination renamed; the fade-out reads it
    final shown = _opacityNow;
    _enter.stop();
    if (shown <= 0.01) {
      _swapAndFadeIn();
      return;
    }
    _leaving = true;
    _exit.value = shown;
    _exit
        .animateTo(0,
            duration: _exit.duration! * shown, curve: _accelerate)
        .whenCompleteOrCancel(() {
      if (mounted && _leaving) _swapAndFadeIn();
    });
  }

  void _swapAndFadeIn() {
    _leaving = false;
    setState(() => _shown = widget.currentIndex);
    _exit.value = 1;
    _enter.forward(from: 0);
  }

  Widget _layer(int i) {
    final base = _pgBase;
    final turning = base != null;
    final visible = i == _shown || (turning && i == base);
    Widget child = widget.children[i];
    if (turning && i == _settingsIndex) {
      child = ZenPhonePageTransitionsBuilder.arriving(context, _pg, child);
    } else if (turning && i == base) {
      child = ZenPhonePageTransitionsBuilder.covered(_pg, child);
    }
    return Offstage(
      offstage: !visible,
      child: TickerMode(enabled: visible, child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_usesFadeThrough) {
      return AnimatedBuilder(
        animation: Listenable.merge([_exit, _enter]),
        child: Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              KeyedSubtree(key: ValueKey('tab$i'), child: _layer(i)),
          ],
        ),
        builder: (context, child) {
          final o = _opacityNow;
          if (o >= 1 && _enter.value >= 1) return child!;
          final scale = 0.92 + 0.08 * _decelerate.transform(_enter.value);
          return Opacity(
            opacity: o.clamp(0.0, 1.0),
            child: Transform.scale(scale: scale, child: child),
          );
        },
      );
    }
    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: PageView(
        scrollDirection: Axis.horizontal,
        physics: widget.swipeable
            ? const PageScrollPhysics()
            : const NeverScrollableScrollPhysics(),
        controller: controller,
        children: widget.children,
      ),
    );
  }
}

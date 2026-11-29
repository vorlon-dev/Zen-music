// ZenMusic · vorlon-dev
// Settings — Metrolist-style: large collapsing title, search pill,
// grouped rounded cards. Lazy + light for low-end devices.

import 'dart:io';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:zenmusic/mobile/widgets/defer_until_settled.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zenmusic/desktop/core/widgets/brand_logos.dart';
import 'package:zenmusic/desktop/lossless/lossless_quality.dart';
import 'package:zenmusic/desktop/lossless/lossless_quality_page.dart';
import 'package:zenmusic/desktop/screens/library/backdrop_page.dart';
import 'package:zenmusic/desktop/screens/library/crossfade_page.dart';
import 'package:zenmusic/desktop/screens/library/friends_feed_page.dart';
import 'package:zenmusic/desktop/screens/library/lastfm_page.dart';
import 'package:zenmusic/desktop/screens/offline/offline_cache_page.dart';
import 'package:zenmusic/desktop/screens/player/player_skins.dart';
import 'package:zenmusic/desktop/screens/settings/cubit/settings_system_cubit.dart';
import 'package:zenmusic/desktop/screens/settings/lyric_sources_page.dart';
import 'package:zenmusic/desktop/screens/settings/seek_bar_page.dart';
import 'package:zenmusic/desktop/services/appearance_prefs.dart';
import 'package:zenmusic/desktop/services/l10n.dart';
import 'package:zenmusic/desktop/services/lyrics_overlay_bridge.dart';
import 'package:zenmusic/desktop/services/mini_player_bridge.dart';
import 'package:zenmusic/desktop/spotify/spotify_auth.dart';
import 'package:zenmusic/desktop/utils/adaptive_widgets/adaptive_widgets.dart';
import 'package:zenmusic/desktop/utils/zen_icons.dart';
import 'package:zenmusic/desktop/utils/zen_settings_kit.dart';
import 'package:zenmusic/desktop/utils/zen_slider.dart';
import 'package:zenmusic/desktop/ytmusic/ytm_auth.dart';

const _repoUrl = 'https://github.com/vorlon-dev/Zen-music';

const _bigRadius = 20.0;
const _smallRadius = 4.0;

Future<void> _openUrl(String url) async {
  final uri = Uri.parse(url);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

/// Big outer corners, small inner corners — like Metrolist's grouped cards.
ShapeBorder _groupShape(int index, int count) {
  final top = index == 0 ? _bigRadius : _smallRadius;
  final bottom = index == count - 1 ? _bigRadius : _smallRadius;
  return RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(top),
      bottom: Radius.circular(bottom),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SettingsSystemCubit()..load(),
      child: const Scaffold(body: _SettingsBody()),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Data
// ─────────────────────────────────────────────────────────────────────────────

class _Item {
  const _Item(
      this.icon,
      this.title, {
        this.subtitle,
        this.keywords = const [],
        this.onTap,
        this.leading,
        this.external = false,
        this.chevron = true,
        this.listenable,
        this.liveSubtitle,
        this.custom,
      });

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<String> keywords;
  final VoidCallback? onTap;
  final Widget? leading;
  final bool external;
  final bool chevron;
  final Listenable? listenable;
  final String Function()? liveSubtitle;
  final Widget Function(BuildContext, ShapeBorder)? custom;

  bool matches(String q) {
    if (q.isEmpty) return true;
    final hay = '$title ${subtitle ?? ''} ${keywords.join(' ')}'.toLowerCase();
    return hay.contains(q);
  }
}

class _Group {
  const _Group(this.title, this.items);
  final String title;
  final List<_Item> items;
}

List<_Group> _buildGroups(BuildContext context) {
  void push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => DeferUntilSettled(builder: (_) => page)));

  return [
    _Group('Interface', [
      _Item(ZenIcons.appearance, 'Appearance'.tr,
          subtitle: 'Theme, colors and lyrics'.tr,
          keywords: const ['theme', 'dark', 'color', 'material', 'lyrics'],
          onTap: () => context.go('/settings/appearance')),
      _Item(ZenIcons.youtube, 'Content and region'.tr,
          subtitle: 'Country, language and content type'.tr,
          keywords: const ['region', 'country', 'language', 'content'],
          onTap: () => context.go('/settings/services/ytmusic')),
      _Item(Icons.language, 'Language'.tr,
          keywords: const ['language', 'translate', 'hindi', 'spanish', 'arabic'],
          listenable: L10n.lang,
          liveSubtitle: () => kAppLanguages[L10n.lang.value] ?? 'English',
          onTap: () => showLanguageDialog(context)),
      _Item(ZenIcons.playerScreen, 'Player screen'.tr,
          keywords: const ['skin', 'layout', 'ui', 'player'],
          listenable: PlayerSkinPrefs.skin,
          liveSubtitle: () =>
          PlayerSkin.fromName(PlayerSkinPrefs.skin.value).label,
          onTap: () => push(const PlayerSkinPage())),
      _Item(ZenIcons.seekBar, 'Seek bar'.tr,
          keywords: const ['slider', 'progress', 'wave', 'style'],
          listenable: AppearancePrefs.sliderStyle,
          liveSubtitle: () =>
          ZenSliderStyle.fromName(AppearancePrefs.sliderStyle.value).label,
          onTap: () => push(const SeekBarPage())),
      if (Platform.isAndroid)
        _Item(Icons.image_outlined, 'Logo'.tr,
            subtitle: 'Pick the launcher icon'.tr,
            keywords: const ['logo', 'icon', 'launcher', 'app icon', 'theme'],
            onTap: () => context.push('/logo')),
    ]),
    _Group('Playback', [
      _Item(ZenIcons.player, 'Player'.tr,
          subtitle: 'Playback, equalizer and queue'.tr,
          keywords: const ['equalizer', 'eq', 'audio', 'playback'],
          onTap: () => context.go('/settings/player')),
      _Item(Icons.equalizer_rounded, 'Equalizer'.tr,
          subtitle: '15 bands, presets and bass boost'.tr,
          keywords: const ['equalizer', 'eq', 'bass', 'treble', 'preset'],
          onTap: () => context.go('/settings/player/equalizer')),
      _Item(Icons.compare_arrows, 'Crossfade'.tr,
          subtitle: 'Fade between tracks'.tr,
          keywords: const ['crossfade', 'fade', 'transition', 'gapless'],
          onTap: () => push(const CrossfadePage())),
      _Item(Icons.high_quality, 'Song quality'.tr,
          keywords: const [
            'quality', 'lossless', 'flac', 'hifi', 'hi-res', '320kbps',
            'bitrate', 'cd',
          ],
          listenable: LosslessPrefs.index,
          liveSubtitle: () {
            final tiers = LosslessQuality.values;
            final i = LosslessPrefs.index.value;
            return tiers[i < 0 ? 0 : (i >= tiers.length ? tiers.length - 1 : i)]
                .label;
          },
          onTap: () => push(const LosslessQualityPage())),
      _Item(Icons.lyrics, 'Lyric sources'.tr,
          subtitle: 'Choose and order where lyrics come from'.tr,
          keywords: const ['lyrics', 'sources', 'word sync', 'syllable'],
          onTap: () => push(const LyricSourcesPage())),
    ]),
    _Group('Accounts and services', [
      _Item(ZenIcons.connected, 'YouTube Music'.tr,
          keywords: const [
            'youtube', 'ytmusic', 'login', 'account', 'google', 'feed',
            'taste', 'personalized',
          ],
          custom: (_, shape) => _AccountTile(
            shape: shape,
            logo: const ZenBrandTile(ZenBrands.ytmusic),
            title: 'YouTube Music'.tr,
            loggedIn: YtmAuth.instance.loggedIn,
            connectedSubtitle: 'Connected — your home feed follows your taste',
            cookieHint: 'Paste cookies.txt content or a cookie '
                'header from music.youtube.com',
            onConnectedTap: (c) => c.go('/settings/services/ytmusic'),
            onLogin: (c) async {
              await c.push('/ytm-login');
              YtmAuth.instance.load();
            },
            onLogout: () => YtmAuth.instance.logout(),
            onCookieLogin: (t) => YtmAuth.instance.loginWithCookies(t),
          )),
      _Item(ZenIcons.connected, 'Spotify',
          keywords: const ['spotify', 'login', 'account', 'cookie'],
          custom: (_, shape) => _AccountTile(
            shape: shape,
            logo: const ZenBrandTile(ZenBrands.spotify),
            title: 'Spotify',
            loggedIn: SpotifyAuth.instance.loggedIn,
            connectedSubtitle: 'Connected — tap to open your library',
            cookieHint: 'Paste sp_dc cookie or cookies.txt content',
            onConnectedTap: (c) => c.push('/saved/spotify_library'),
            onLogin: (c) async {
              await c.push('/spotify-login');
              await SpotifyAuth.instance.load();
            },
            onLogout: () => SpotifyAuth.instance.logout(),
            onCookieLogin: (t) => SpotifyAuth.instance.login(t),
          )),
      _Item(Icons.graphic_eq, 'Last.fm',
          subtitle: 'Scrobble your plays'.tr,
          keywords: const ['lastfm', 'last.fm', 'scrobble', 'music'],
          leading: const ZenBrandTile(ZenBrands.lastfm),
          onTap: () => push(const LastfmPage())),
      _Item(Icons.group, 'Friends feed'.tr,
          subtitle: 'What your Last.fm friends are playing'.tr,
          keywords: const ['friends', 'lastfm', 'social', 'scrobble'],
          onTap: () => push(const FriendsFeedPage())),
    ]),
    if (Platform.isWindows)
      _Group('Desktop', [
        _Item(Icons.picture_in_picture_alt, 'Mini player'.tr,
            subtitle: 'Float the controls'.tr,
            keywords: const ['mini', 'player', 'floating', 'window'],
            chevron: false,
            onTap: () => MiniPlayerBridge.instance.openMiniPlayer()),
        _Item(Icons.lyrics, 'Lyrics overlay'.tr,
            subtitle: 'Floating sing-along'.tr,
            keywords: const ['lyrics', 'overlay', 'floating', 'sing'],
            chevron: false,
            onTap: () => LyricsOverlayBridge.instance.openOverlay()),
        _Item(Icons.smart_display, 'Video backdrop'.tr,
            subtitle: 'Song video behind the player'.tr,
            keywords: const ['backdrop', 'video', 'blur', 'background'],
            onTap: () => push(const BackdropPage())),
      ]),
    _Group('Privacy and security', [
      _Item(ZenIcons.privacy, 'Privacy'.tr,
          subtitle: 'History and data controls'.tr,
          keywords: const ['history', 'data'],
          onTap: () => context.go('/settings/privacy')),
    ]),
    _Group('Storage and data', [
      _Item(ZenIcons.backup, 'Backup and storage'.tr,
          subtitle: 'Back up, restore and manage space'.tr,
          keywords: const ['export', 'import', 'cache', 'downloads'],
          onTap: () => context.go('/settings/backup_storage')),
      _Item(Icons.offline_pin_outlined, 'Offline cache'.tr,
          subtitle: 'Auto-cached songs'.tr,
          keywords: const ['offline', 'cache', 'download', 'space'],
          onTap: () => push(const OfflineCachePage())),
    ]),
    _Group('Application and about', [
      _Item(ZenIcons.update, 'Check for updates'.tr,
          subtitle: 'Opens the releases page'.tr,
          keywords: const ['github', 'release', 'download'],
          external: true,
          onTap: () => _openUrl('$_repoUrl/releases')),
      _Item(ZenIcons.about, 'About'.tr,
          subtitle: 'Version, licenses and credits'.tr,
          keywords: const ['version', 'license', 'credits'],
          onTap: () => context.go('/settings/about')),
      _Item(Icons.code, 'Source code'.tr,
          subtitle: 'github.com/vorlon-dev/Zen-music',
          keywords: const ['github', 'code', 'repo', 'star'],
          leading: const ZenBrandTile(ZenBrands.github),
          external: true,
          onTap: () => _openUrl(_repoUrl)),
      _Item(Icons.star_outline_rounded, 'Star on GitHub'.tr,
          subtitle: 'Support the project'.tr,
          keywords: const ['star', 'support', 'rate'],
          external: true,
          onTap: () => _openUrl(_repoUrl)),
      _Item(Icons.bug_report_outlined, 'Report a problem'.tr,
          subtitle: 'Open an issue on GitHub'.tr,
          keywords: const ['bug', 'issue', 'feedback', 'help'],
          external: true,
          onTap: () => _openUrl('$_repoUrl/issues/new')),
      _Item(Icons.ios_share_rounded, 'Share ZenMusic'.tr,
          subtitle: 'Send the download link to a friend'.tr,
          keywords: const ['share', 'invite', 'friend'],
          chevron: false,
          onTap: () => SharePlus.instance.share(ShareParams(
            text: 'ZenMusic – YouTube Music and Spotify in one player: '
                '$_repoUrl/releases',
          ))),
    ]),
  ];
}

// ─────────────────────────────────────────────────────────────────────────────
// Body
// ─────────────────────────────────────────────────────────────────────────────

class _SettingsBody extends StatefulWidget {
  const _SettingsBody();

  @override
  State<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<_SettingsBody> {
  // Only the list listens to this; the search field never rebuilds.
  final _query = ValueNotifier<String>('');

  @override
  void initState() {
    super.initState();
    SpotifyAuth.instance.load();
    YtmAuth.instance.load();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              pinned: true,
              automaticallyImplyLeading: true,
              title: Text('Settings'.tr),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: _SearchPill(
                  onChanged: (v) => _query.value = v.trim().toLowerCase(),
                ),
              ),
            ),
            ValueListenableBuilder<String>(
              valueListenable: _query,
              builder: (context, q, _) {
                final children = <Widget>[];

                if (q.isEmpty && Platform.isAndroid) {
                  children.add(const _BatteryBanner());
                }

                var hasResults = false;
                for (final g in _buildGroups(context)) {
                  final items = g.items.where((e) => e.matches(q)).toList();
                  if (items.isEmpty) continue;
                  hasResults = true;
                  children.add(_SectionHeader(g.title));
                  for (var i = 0; i < items.length; i++) {
                    children.add(_Tile(items[i], _groupShape(i, items.length)));
                  }
                }

                if (!hasResults) {
                  return SliverToBoxAdapter(child: _NoResults(query: q));
                }

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                  sliver: SliverList.list(children: children),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: 'Search settings'.tr,
        filled: true,
        fillColor: cs.surfaceContainerHigh,
        prefixIcon: const Icon(Icons.search),
        contentPadding: const EdgeInsets.symmetric(vertical: 18),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(32),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title.tr,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// One card row. Plain Material + ListTile: no Ink-in-scroll, hard-edge clip.
Widget _card(
    BuildContext context, {
      required ShapeBorder shape,
      required Widget leading,
      required Widget title,
      Widget? subtitle,
      Widget? trailing,
      VoidCallback? onTap,
    }) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 3),
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      shape: shape,
      clipBehavior: Clip.hardEdge,
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        leading: leading,
        title: title,
        subtitle: subtitle,
        trailing: trailing,
        onTap: onTap,
      ),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile(this.item, this.shape);
  final _Item item;
  final ShapeBorder shape;

  @override
  Widget build(BuildContext context) {
    if (item.custom != null) return item.custom!(context, shape);
    final l = item.listenable;
    if (l == null) return _row(context, item.subtitle);
    return ListenableBuilder(
      listenable: l,
      builder: (c, _) => _row(c, item.liveSubtitle!()),
    );
  }

  Widget _row(BuildContext context, String? subtitle) {
    final cs = Theme.of(context).colorScheme;
    Widget? trailing;
    if (item.external) {
      trailing =
          Icon(ZenIcons.openExternal, size: 18, color: cs.onSurfaceVariant);
    } else if (item.chevron) {
      trailing = Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant);
    }
    return _card(
      context,
      shape: shape,
      leading: item.leading ?? Icon(item.icon, color: cs.onSurfaceVariant),
      title: Text(item.title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: trailing,
      onTap: item.onTap,
    );
  }
}

class _BatteryBanner extends StatelessWidget {
  const _BatteryBanner();

  @override
  Widget build(BuildContext context) {
    return BlocSelector<SettingsSystemCubit, SettingsSystemState, bool>(
      selector: (s) =>
      s is SettingsSystemLoaded && s.isBatteryOptimizationDisabled != true,
      builder: (context, show) {
        if (!show) return const SizedBox.shrink();
        final cs = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Material(
            color: cs.errorContainer,
            borderRadius: BorderRadius.circular(_bigRadius),
            clipBehavior: Clip.hardEdge,
            child: ListTile(
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              leading: Icon(ZenIcons.battery, color: cs.onErrorContainer),
              title: Text('Battery optimisation is on'.tr,
                  style: TextStyle(color: cs.onErrorContainer)),
              subtitle: Text(
                  'Turn it off so music keeps playing in the background.'.tr,
                  style: TextStyle(color: cs.onErrorContainer)),
              onTap: () => context
                  .read<SettingsSystemCubit>()
                  .requestBatteryOptimizationIgnore(),
            ),
          ),
        );
      },
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 64),
      child: Center(
        child: Text(
          'No settings match "$query"',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Account tile (Spotify / YouTube Music)
// ─────────────────────────────────────────────────────────────────────────────

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.shape,
    required this.logo,
    required this.title,
    required this.loggedIn,
    required this.connectedSubtitle,
    required this.cookieHint,
    required this.onConnectedTap,
    required this.onLogin,
    required this.onLogout,
    required this.onCookieLogin,
  });

  final ShapeBorder shape;
  final Widget logo;
  final String title;
  final ValueListenable<bool> loggedIn;
  final String connectedSubtitle;
  final String cookieHint;
  final void Function(BuildContext) onConnectedTap;
  final Future<void> Function(BuildContext) onLogin;
  final VoidCallback onLogout;
  final Future<String?> Function(String) onCookieLogin;

  void _showLoginSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(ZenIcons.connected),
              title: Text('Log in'.tr),
              onTap: () {
                Navigator.pop(sheet);
                onLogin(context);
              },
            ),
            ListTile(
              leading: Icon(ZenIcons.key),
              title: Text('Use cookies instead'.tr),
              onTap: () {
                Navigator.pop(sheet);
                showDialog<void>(
                  context: context,
                  builder: (_) =>
                      _CookieDialog(hint: cookieHint, login: onCookieLogin),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ValueListenableBuilder<bool>(
      valueListenable: loggedIn,
      builder: (context, on, _) => _card(
        context,
        shape: shape,
        leading: logo,
        title: Text(title),
        subtitle: Text(on ? connectedSubtitle : 'Not connected',
            maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: on
            ? OutlinedButton(onPressed: onLogout, child: Text('Log out'.tr))
            : Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
        onTap: on ? () => onConnectedTap(context) : () => _showLoginSheet(context),
      ),
    );
  }
}

class _CookieDialog extends StatefulWidget {
  const _CookieDialog({required this.hint, required this.login});
  final String hint;
  final Future<String?> Function(String) login;

  @override
  State<_CookieDialog> createState() => _CookieDialogState();
}

class _CookieDialogState extends State<_CookieDialog> {
  final _ctrl = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await widget.login(_ctrl.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && mounted) {
      setState(() => _ctrl.text = data!.text!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Log in with cookies'.tr),
      content: TextField(
        controller: _ctrl,
        maxLines: _hide ? 1 : 3,
        obscureText: _hide,
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: _error,
          errorMaxLines: 3,
          prefixIcon: Icon(ZenIcons.key, size: 18),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Paste'.tr,
                icon: Icon(ZenIcons.paste, size: 18),
                onPressed: _paste,
              ),
              IconButton(
                tooltip: _hide ? 'Show' : 'Hide',
                icon: Icon(_hide ? ZenIcons.eye : ZenIcons.eyeOff, size: 18),
                onPressed: () => setState(() => _hide = !_hide),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'.tr),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : Text('Log in'.tr),
        ),
      ],
    );
  }
}
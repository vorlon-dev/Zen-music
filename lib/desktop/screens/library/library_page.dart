// ZenMusic · vorlon-dev
// Library page — Metrolist-style gradient cover tiles, light on low-end devices.

import 'dart:collection';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:zenmusic/desktop/screens/library/cubit/library_cubit.dart';
import 'package:zenmusic/desktop/services/l10n.dart';
import 'package:zenmusic/desktop/services/library.dart';
import 'package:zenmusic/desktop/themes/text_styles.dart';
import 'package:zenmusic/desktop/utils/adaptive_widgets/adaptive_widgets.dart';
import 'package:zenmusic/desktop/utils/bottom_modals.dart';
import 'package:zenmusic/desktop/utils/internet_guard.dart';
import 'package:zenmusic/desktop/utils/playlist_thumbnail.dart';

/// Put the 6 webp files in this folder and list it in pubspec.yaml:
///   flutter:
///     assets:
///       - assets/library_covers/
const _coverDir = 'assets/library_covers';
const _coverLiked = '$_coverDir/library_cover_liked.webp';
const _coverDownloaded = '$_coverDir/library_cover_downloaded.webp';
const _coverTop100 = '$_coverDir/library_cover_top100.webp';
const _coverCached = '$_coverDir/library_cover_cached.webp';
const _coverUploaded = '$_coverDir/library_cover_uploaded.webp';
const _coverHistory = '$_coverDir/library_cover_history.webp';

const _tileRadius = 20.0;

class LibraryPage extends StatelessWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => LibraryCubit(GetIt.I<LibraryService>())..loadLibrary(),
      child: InternetGuard(
        child: Scaffold(
          appBar: AppBar(
            title: Text('Saved'.tr, style: appBarTitleStyle()),
            centerTitle: true,
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                onPressed: () => Modals.showImportplaylistModal(context),
                icon: const Icon(Icons.import_export_outlined, size: 25),
              ),
              IconButton(
                onPressed: () => Modals.showCreateplaylistModal(context),
                icon: const Icon(Icons.add, size: 25),
              ),
            ],
          ),
          body: BlocBuilder<LibraryCubit, LibraryState>(
            builder: (context, state) => switch (state) {
              LibraryLoading() => const Center(child: AdaptiveProgressRing()),
              LibraryError(:final message) => Center(child: Text(message)),
              LibraryLoaded(
                  :final playlists,
                  :final favouritesCount,
                  :final downloadsCount,
                  :final historyCount
              ) =>
                  _LibraryBody(
                    playlists: playlists,
                    favouritesCount: favouritesCount,
                    downloadsCount: downloadsCount,
                    historyCount: historyCount,
                  ),
            },
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _TileData {
  const _TileData({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.onSecondaryTap,
    this.cover,
    this.icon,
    this.tone = _Tone.neutral,
    this.playlist,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final VoidCallback? onSecondaryTap;
  final String? cover; // gradient asset
  final IconData? icon; // used when there is no cover
  final _Tone tone;
  final Map? playlist;
}

enum _Tone { neutral, primary, secondary, tertiary }

/// Picks a gradient cover for the built-in playlists by name.
String? _coverForTitle(String title) {
  final t = title.toLowerCase();
  if (t.contains('top 100') || t.contains('top100') || t.contains('top songs')) {
    return _coverTop100;
  }
  if (t.contains('cache')) return _coverCached;
  if (t.contains('upload')) return _coverUploaded;
  return null;
}

class _LibraryBody extends StatelessWidget {
  const _LibraryBody({
    required this.playlists,
    this.favouritesCount = 0,
    this.downloadsCount = 0,
    this.historyCount = 0,
  });

  final Map playlists;
  final int favouritesCount;
  final int downloadsCount;
  final int historyCount;

  @override
  Widget build(BuildContext context) {
    final tiles = <_TileData>[
      _TileData(
        title: 'Favourites',
        subtitle: '$favouritesCount songs',
        cover: _coverLiked,
        icon: AdaptiveIcons.heart_fill,
        onTap: () => context.push('/saved/favourites_page'),
      ),
      _TileData(
        title: 'Downloads',
        subtitle: '$downloadsCount songs',
        cover: _coverDownloaded,
        icon: AdaptiveIcons.download,
        onTap: () => context.push('/saved/downloads_page'),
      ),
      _TileData(
        title: 'History',
        subtitle: '$historyCount songs',
        cover: _coverHistory,
        icon: Icons.history,
        tone: _Tone.tertiary,
        onTap: () => context.push('/saved/history_page'),
      ),
    ];

    final sorted = SplayTreeMap.from(playlists);
    for (final entry in sorted.entries) {
      if (entry.value == null) continue;
      final key = entry.key;
      final item = entry.value;
      final isPredefined = item['isPredefined'] == true;
      final title = (item['title'] ?? '').toString();

      tiles.add(_TileData(
        title: title,
        subtitle: (item['songs'] != null || item['isPredefined'] == true)
            ? (isPredefined ? '${item['subtitle'] ?? ''}' : '${item['songs'].length} songs')
            : '',
        playlist: item,
        cover: isPredefined ? _coverForTitle(title) : null,
        onTap: () {
          if (isPredefined) {
            context.push('/browse', extra: {
              'endpoint': item['endpoint'].cast<String, dynamic>(),
            });
          } else {
            context.push('/saved/playlist_details', extra: {'playlistkey': key});
          }
        },
        onSecondaryTap: () {
          if (item['videoId'] == null && item['playlistId'] != null) {
            Modals.showPlaylistBottomModal(context, item);
          } else if (item['isPredefined'] == false) {
            Modals.showPlaylistBottomModal(context, {...item, 'playlistId': key});
          }
        },
      ));
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        childAspectRatio: 0.8,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: tiles.length,
      itemBuilder: (context, i) => _LibraryCard(tiles[i]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _LibraryCard extends StatelessWidget {
  const _LibraryCard(this.data);
  final _TileData data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdaptiveInkWell(
      borderRadius: BorderRadius.circular(_tileRadius),
      onTap: data.onTap,
      onSecondaryTap: data.onSecondaryTap,
      onLongPress: data.onSecondaryTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _Cover(data)),
          const SizedBox(height: 8),
          Text(
            data.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          if (data.subtitle.isNotEmpty)
            Text(
              data.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover(this.data);
  final _TileData data;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(_tileRadius);

    // 1) Gradient cover (icon is already baked into the image).
    if (data.cover != null) {
      return ClipRRect(
        borderRadius: radius,
        clipBehavior: Clip.hardEdge,
        child: Image.asset(
          data.cover!,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          cacheWidth: 360, // decode small — saves RAM on low-end phones
          filterQuality: FilterQuality.low,
          gaplessPlayback: true,
        ),
      );
    }

    final item = data.playlist;

    // 2) User / predefined playlist artwork.
    if (item != null) {
      if (item['isPredefined'] == true && item['thumbnails'] != null) {
        return ClipRRect(
          borderRadius: radius,
          clipBehavior: Clip.hardEdge,
          child: CachedNetworkImage(
            imageUrl: item['thumbnails']
                .first['url']
                .replaceAll('w540-h225', 'w512-h512'),
            fit: BoxFit.cover,
            memCacheWidth: 360,
            fadeInDuration: Duration.zero,
          ),
        );
      }
      if (item['songs'] != null && item['songs'].isNotEmpty) {
        return PlaylistThumbnail(
          playslist: item['songs'],
          size: 200,
          radius: _tileRadius,
        );
      }
    }

    // 3) Tonal fallback with the original icon (Metrolist-style container colors).
    final (bg, fg) = switch (data.tone) {
      _Tone.primary => (cs.primaryContainer, cs.onPrimaryContainer),
      _Tone.secondary => (cs.secondaryContainer, cs.onSecondaryContainer),
      _Tone.tertiary => (cs.tertiaryContainer, cs.onTertiaryContainer),
      _Tone.neutral => (cs.surfaceContainerHighest, cs.onSurfaceVariant),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: bg, borderRadius: radius),
      child: Center(
        child: Icon(
          data.icon ?? CupertinoIcons.music_note_list,
          size: 40,
          color: fg,
        ),
      ),
    );
  }
}
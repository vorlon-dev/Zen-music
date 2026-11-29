// ZenMusic · vorlon-dev
// Appearance — colored icon tiles + one card per section (uses zen_metro_kit.dart).

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:zenmusic/desktop/backdrop/windows_backdrop_service.dart';
import 'package:zenmusic/desktop/screens/library/crossfade_page.dart';
import 'package:zenmusic/desktop/screens/player/player_skins.dart';
import 'package:zenmusic/desktop/screens/settings/appearance/cubit/appearance_cubit.dart';
import 'package:zenmusic/desktop/services/appearance_prefs.dart';
import 'package:zenmusic/desktop/services/l10n.dart';
import 'package:zenmusic/desktop/services/lyric_motion.dart';
import 'package:zenmusic/desktop/services/lyric_styles.dart';
import 'package:zenmusic/desktop/services/lyric_translation.dart';
import 'package:zenmusic/desktop/services/lyrics_overlay_bridge.dart';
import 'package:zenmusic/desktop/services/lyrics_romanizer.dart';
import 'package:zenmusic/desktop/services/lyrics_translator.dart';
import 'package:zenmusic/desktop/services/mini_player_bridge.dart';
import 'package:zenmusic/desktop/utils/zen_icons.dart';
import 'package:zenmusic/desktop/utils/zen_metro_kit.dart';
import 'package:zenmusic/desktop/utils/zen_slider.dart';

class AppearancePage extends StatelessWidget {
  const AppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => AppearanceCubit(),
      child: BlocBuilder<AppearanceCubit, AppearanceState>(
        builder: (context, state) {
          final s = state as AppearanceLoaded;
          final cubit = context.read<AppearanceCubit>();

          return MetroPage(
            title: 'Appearance'.tr,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: _ThemePreview(),
              ),

              // ── Theme ──────────────────────────────────────────────────
              MetroSection(title: 'Theme'.tr, children: [
                MetroSegmented<ThemeMode>(
                  value: s.themeMode,
                  options: [
                    (ThemeMode.system, 'System'.tr, Icons.brightness_auto_rounded),
                    (ThemeMode.light, 'Light'.tr, Icons.light_mode_rounded),
                    (ThemeMode.dark, 'Dark'.tr, Icons.dark_mode_rounded),
                  ],
                  onChanged: cubit.setThemeMode,
                ),
                MetroChoiceRow<String>(
                  icon: ZenIcons.appearance,
                  color: MetroColors.lavender,
                  title: 'Style'.tr,
                  value: s.uiTheme,
                  options: [
                    ('classic', 'Classic'.tr),
                    ('liquid', 'Liquid Glass'.tr),
                    ('m3', 'Material 3'.tr),
                  ],
                  onChanged: cubit.setUiTheme,
                ),
                MetroSwitchRow(
                  icon: ZenIcons.amoled,
                  color: MetroColors.grey,
                  title: 'Pure black background'.tr,
                  subtitle: 'Saves power on OLED screens'.tr,
                  value: s.amoledBlack,
                  onChanged: cubit.setAmoledBlack,
                ),
                MetroSwitchRow(
                  icon: ZenIcons.dynamicColor,
                  color: MetroColors.magenta,
                  title: 'Dynamic colors'.tr,
                  subtitle: 'Take colors from the current song'.tr,
                  value: s.dynamicColors,
                  onChanged: cubit.setDynamicColors,
                ),
              ]),

              // ── Player ─────────────────────────────────────────────────
              MetroSection(title: 'Player'.tr, children: [
                ValueListenableBuilder<String>(
                  valueListenable: PlayerSkinPrefs.skin,
                  builder: (context, name, _) => MetroChoiceRow<String>(
                    icon: ZenIcons.playerScreen,
                    color: MetroColors.red,
                    title: 'Player screen'.tr,
                    // Normalise unknown / legacy values.
                    value: PlayerSkin.fromName(name).name,
                    options: [
                      for (final p in PlayerSkin.choosable) (p.name, p.label),
                    ],
                    onChanged: PlayerSkinPrefs.set,
                  ),
                ),
                ValueListenableBuilder<String>(
                  valueListenable: AppearancePrefs.sliderStyle,
                  builder: (context, style, _) => MetroChoiceRow<String>(
                    icon: ZenIcons.seekBar,
                    color: MetroColors.coral,
                    title: 'Seek bar'.tr,
                    value: ZenSliderStyle.fromName(style).name,
                    options: [
                      for (final st in ZenSliderStyle.values) (st.name, st.label),
                    ],
                    onChanged: AppearancePrefs.setSliderStyle,
                  ),
                ),
                MetroRow(
                  icon: Icons.compare_arrows,
                  color: MetroColors.cyan,
                  title: 'Crossfade'.tr,
                  subtitle: 'Smooth volume fade between tracks'.tr,
                  chevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CrossfadePage()),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: AppearancePrefs.canvasEnabled,
                  builder: (context, on, _) => MetroSwitchRow(
                    icon: ZenIcons.animatedBg,
                    color: MetroColors.indigo,
                    title: 'Song backdrop'.tr,
                    subtitle:
                    'Video behind the player · 9:16 mobile · 16:9 desktop',
                    value: on,
                    onChanged: (v) {
                      AppearancePrefs.setCanvasEnabled(v);
                      if (Platform.isWindows) {
                        WindowsBackdropService.instance.setEnabled(v);
                      }
                    },
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: AppearancePrefs.keepScreenOn,
                  builder: (context, on, _) => MetroSwitchRow(
                    icon: ZenIcons.screenOn,
                    color: MetroColors.amber,
                    title: 'Keep screen on for lyrics'.tr,
                    value: on,
                    onChanged: AppearancePrefs.setKeepScreenOn,
                  ),
                ),
              ]),

              // ── Desktop ────────────────────────────────────────────────
              if (Platform.isWindows)
                MetroSection(title: 'Desktop'.tr, children: [
                  MetroRow(
                    icon: Icons.picture_in_picture_alt,
                    color: MetroColors.teal,
                    title: 'Mini player'.tr,
                    subtitle: 'Float the controls in a small window'.tr,
                    onTap: () => MiniPlayerBridge.instance.openMiniPlayer(),
                  ),
                  MetroRow(
                    icon: Icons.lyrics,
                    color: MetroColors.magenta,
                    title: 'Lyrics overlay'.tr,
                    subtitle: 'Pinned always-on-top sing-along window'.tr,
                    onTap: () => LyricsOverlayBridge.instance.openOverlay(),
                  ),
                ]),

              // ── Lyrics ─────────────────────────────────────────────────
              MetroSection(title: 'Lyrics'.tr, children: [
                ValueListenableBuilder<LyricStyle>(
                  valueListenable: LyricStylePrefs.style,
                  builder: (context, st, _) => MetroChoiceRow<LyricStyle>(
                    icon: Icons.style,
                    color: MetroColors.magenta,
                    title: 'Lyric style'.tr,
                    value: st,
                    options: [for (final x in LyricStyle.values) (x, x.label)],
                    onChanged: LyricStylePrefs.set,
                  ),
                ),
                ValueListenableBuilder<LyricMotion>(
                  valueListenable: LyricMotionPrefs.motion,
                  builder: (context, m, _) => MetroChoiceRow<LyricMotion>(
                    icon: Icons.animation,
                    color: MetroColors.orange,
                    title: 'Lyric animation'.tr,
                    value: m,
                    options: [for (final x in LyricMotion.values) (x, x.label)],
                    onChanged: LyricMotionPrefs.set,
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: LyricsRomanizer.instance.mode,
                  builder: (context, m, _) => MetroChoiceRow<int>(
                    icon: Icons.sort_by_alpha,
                    color: MetroColors.teal,
                    title: 'Romanize lyrics'.tr,
                    value: m,
                    options: [
                      (0, 'Off'.tr),
                      (1, 'Under the line'.tr),
                      (2, 'Replace the line'.tr),
                    ],
                    onChanged: LyricsRomanizer.instance.set,
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: LyricsTranslation.instance.enabled,
                  builder: (context, on, _) => MetroSwitchRow(
                    icon: Icons.translate,
                    color: MetroColors.blue,
                    title: 'Show lyrics translation'.tr,
                    subtitle: 'Translated line under each lyric',
                    value: on,
                    onChanged: LyricsTranslation.instance.setEnabled,
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: LyricsTranslation.instance.version,
                  builder: (context, _, __) => MetroChoiceRow<String>(
                    icon: Icons.translate,
                    color: MetroColors.cyan,
                    title: 'Translate lyrics to'.tr,
                    value: LyricsTranslator.targetLang,
                    options: [
                      for (final e in kAppLanguages.entries) (e.key, e.value),
                    ],
                    onChanged: LyricsTranslation.instance.setLang,
                  ),
                ),
                ValueListenableBuilder<double>(
                  valueListenable: AppearancePrefs.lyricsTextSize,
                  builder: (context, size, _) => MetroSliderRow(
                    icon: ZenIcons.textSize,
                    color: MetroColors.amber,
                    title: 'Text size'.tr,
                    valueLabel: '${size.round()}',
                    value: size,
                    min: 16,
                    max: 36,
                    divisions: 20,
                    onChanged: AppearancePrefs.setLyricsTextSize,
                  ),
                ),
                ValueListenableBuilder<double>(
                  valueListenable: AppearancePrefs.lyricsLineSpacing,
                  builder: (context, gap, _) => MetroSliderRow(
                    icon: ZenIcons.lineSpacing,
                    color: MetroColors.green,
                    title: 'Line spacing'.tr,
                    valueLabel: '${gap.toStringAsFixed(1)}×',
                    value: gap,
                    min: 1.0,
                    max: 4.0,
                    divisions: 30,
                    onChanged: AppearancePrefs.setLyricsLineSpacing,
                  ),
                ),
                ValueListenableBuilder<String>(
                  valueListenable: AppearancePrefs.lyricsPosition,
                  builder: (context, pos, _) => MetroChoiceRow<String>(
                    icon: ZenIcons.alignment,
                    color: MetroColors.indigo,
                    title: 'Alignment'.tr,
                    value: pos,
                    options: [
                      ('left', 'Left'.tr),
                      ('center', 'Center'.tr),
                      ('right', 'Right'.tr),
                    ],
                    onChanged: AppearancePrefs.setLyricsPosition,
                  ),
                ),
              ]),

              // ── Feedback ───────────────────────────────────────────────
              MetroSection(title: 'Feedback'.tr, children: [
                ValueListenableBuilder<bool>(
                  valueListenable: AppearancePrefs.haptics,
                  builder: (context, on, _) => MetroSwitchRow(
                    icon: ZenIcons.haptics,
                    color: MetroColors.coral,
                    title: 'Haptic feedback'.tr,
                    value: on,
                    onChanged: AppearancePrefs.setHaptics,
                  ),
                ),
              ]),
            ],
          );
        },
      ),
    );
  }
}

/// Static mock mini player drawn with the current theme.
class _ThemePreview extends StatelessWidget {
  const _ThemePreview();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kMetroBig),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primaryContainer,
            Color.lerp(cs.primaryContainer, cs.surface, 0.55)!,
          ],
        ),
      ),
      child: Column(children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Preview'.tr,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: 13,
                  color: cs.onPrimaryContainer.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w600)),
        ),
        const SizedBox(height: 12),
        Container(
          height: 58,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(29),
            border: Border.all(color: cs.outline.withValues(alpha: 0.3)),
          ),
          child: Row(children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: 0.62,
                  strokeWidth: 3,
                  strokeCap: StrokeCap.round,
                  backgroundColor: cs.outline.withValues(alpha: 0.2),
                ),
                CircleAvatar(radius: 18, backgroundColor: cs.tertiaryContainer),
              ]),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your song',
                      style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500)),
                  Text('Artist',
                      style: TextStyle(
                          color: cs.onSurface.withValues(alpha: 0.7),
                          fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.skip_previous_rounded, size: 22, color: cs.onSurface),
            const SizedBox(width: 6),
            CircleAvatar(
              radius: 20,
              backgroundColor: cs.primary,
              child: Icon(Icons.pause_rounded, size: 22, color: cs.onPrimary),
            ),
            const SizedBox(width: 6),
            Icon(Icons.skip_next_rounded, size: 22, color: cs.onSurface),
          ]),
        ),
      ]),
    );
  }
}
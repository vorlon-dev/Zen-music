// ZenMusic · vorlon-dev
// Settings building blocks — colored icon tiles + one big rounded card per
// group (same look as the Settings page).
// Put in: lib/desktop/utils/zen_metro_kit.dart
//
//   MetroPage     large collapsing title (solid bar) + lazy scrolling list
//   MetroSection  plain label + ONE rounded card holding its rows
//   MetroRow / MetroSwitchRow / MetroSliderRow / MetroChoiceRow / MetroSegmented
//   MetroColors   shared tile palette

import 'package:flutter/material.dart';

const double kMetroBig = 24; // group card radius
const double _tileSize = 38;
const double _tileRadius = 12;

/// Tile colors (white glyph on top).
class MetroColors {
  MetroColors._();
  static const lavender = Color(0xFFB48CDB);
  static const blue = Color(0xFF2F80FF);
  static const teal = Color(0xFF1FB5A8);
  static const red = Color(0xFFFF3B5C);
  static const orange = Color(0xFFFF8A1F);
  static const amber = Color(0xFFF2B100);
  static const indigo = Color(0xFF5B5BD6);
  static const cyan = Color(0xFF14A3C7);
  static const magenta = Color(0xFFC84B9E);
  static const green = Color(0xFF2FB36A);
  static const grey = Color(0xFF7C7F8A);
  static const coral = Color(0xFFFF6B4A);
}

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────

class MetroPage extends StatelessWidget {
  const MetroPage({
    super.key,
    required this.title,
    required this.children,
    this.maxWidth = 720,
    this.bottomPadding = 96,
  });

  final String title;
  final List<Widget> children;
  final double maxWidth;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: CustomScrollView(
            slivers: [
              SliverAppBar.large(
                pinned: true,
                // Solid bar: rows must never show through it when scrolling.
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                surfaceTintColor: Colors.transparent,
                scrolledUnderElevation: 0,
                title: Text(title),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(14, 0, 14, bottomPadding),
                sliver: SliverList.list(children: children),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Section: label + one card for all rows (a single Material per group)
// ─────────────────────────────────────────────────────────────────────────────

class MetroSection extends StatelessWidget {
  const MetroSection({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(18, title == null ? 16 : 22, 18, 8),
          child: title == null
              ? null
              : Text(
            title!,
            style: theme.textTheme.titleSmall?.copyWith(
              fontSize: 14,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Material(
          color: theme.colorScheme.surfaceContainer,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kMetroBig),
          ),
          clipBehavior: Clip.hardEdge, // cheaper than antiAlias
          child: Column(children: children),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pieces
// ─────────────────────────────────────────────────────────────────────────────

/// Colored rounded-square icon tile with a white glyph.
class MetroIconTile extends StatelessWidget {
  const MetroIconTile(this.icon, this.color, {super.key});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(_tileRadius),
      ),
      child: SizedBox(
        width: _tileSize,
        height: _tileSize,
        child: Icon(icon, size: 21, color: Colors.white),
      ),
    );
  }
}

ListTile _tile(
    BuildContext context, {
      required IconData icon,
      required Color color,
      required String title,
      String? subtitle,
      Widget? trailing,
      VoidCallback? onTap,
    }) {
  final theme = Theme.of(context);
  return ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    visualDensity: const VisualDensity(horizontal: 0, vertical: -2),
    horizontalTitleGap: 14,
    leading: MetroIconTile(icon, color),
    title: Text(
      title,
      style: theme.textTheme.titleMedium
          ?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w500),
    ),
    subtitle: subtitle == null
        ? null
        : Text(
      subtitle,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 13, color: theme.colorScheme.onSurfaceVariant),
    ),
    trailing: trailing,
    onTap: onTap,
  );
}

Widget _chevron(BuildContext context) => Icon(
  Icons.chevron_right_rounded,
  size: 22,
  color: Theme.of(context).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
);

class MetroRow extends StatelessWidget {
  const MetroRow({
    super.key,
    required this.icon,
    this.color = MetroColors.grey,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.chevron = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    return _tile(
      context,
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      trailing: trailing ?? (chevron ? _chevron(context) : null),
      onTap: onTap,
    );
  }
}

class MetroSwitchRow extends StatelessWidget {
  const MetroSwitchRow({
    super.key,
    required this.icon,
    this.color = MetroColors.grey,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return _tile(
      context,
      icon: icon,
      color: color,
      title: title,
      subtitle: subtitle,
      trailing: Switch(value: value, onChanged: onChanged),
      onTap: () => onChanged(!value),
    );
  }
}

class MetroSliderRow extends StatelessWidget {
  const MetroSliderRow({
    super.key,
    required this.icon,
    this.color = MetroColors.grey,
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 2),
      child: Column(
        children: [
          Row(
            children: [
              MetroIconTile(icon, color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontSize: 15.5, fontWeight: FontWeight.w500),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  valueLabel,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontSize: 13, color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

/// Row that shows the current choice as its subtitle and opens a list in a
/// bottom sheet — replaces heavy inline dropdowns.
class MetroChoiceRow<T> extends StatelessWidget {
  const MetroChoiceRow({
    super.key,
    required this.icon,
    this.color = MetroColors.grey,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    String? label;
    for (final o in options) {
      if (o.$1 == value) {
        label = o.$2;
        break;
      }
    }
    return MetroRow(
      icon: icon,
      color: color,
      title: title,
      subtitle: label,
      chevron: true,
      onTap: () => _showChoiceSheet<T>(
        context,
        title: title,
        value: value,
        options: options,
        onChanged: onChanged,
      ),
    );
  }
}

void _showChoiceSheet<T>(
    BuildContext context, {
      required String title,
      required T value,
      required List<(T, String)> options,
      required ValueChanged<T> onChanged,
    }) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      maxWidth: 720,
    ),
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(title, style: Theme.of(sheet).textTheme.titleMedium),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (_, i) {
                final o = options[i];
                final selected = o.$1 == value;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(o.$2),
                  selected: selected,
                  trailing: selected ? const Icon(Icons.check_rounded) : null,
                  onTap: () {
                    Navigator.pop(sheet);
                    onChanged(o.$1);
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class MetroSegmented<T> extends StatelessWidget {
  const MetroSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<(T, String, IconData?)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<T>(
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: [
            for (final o in options)
              ButtonSegment<T>(
                value: o.$1,
                label: Text(o.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
                icon: o.$3 == null ? null : Icon(o.$3, size: 18),
              ),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      ),
    );
  }
}
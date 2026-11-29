// ZenMusic · vorlon-dev
// Metrolist-style settings building blocks.
// Put in: lib/desktop/utils/zen_metro_kit.dart
//
//   MetroPage     large collapsing title + lazy scrolling list
//   MetroSection  colored label + group of cards (corners are automatic)
//   MetroRow / MetroSwitchRow / MetroSliderRow / MetroChoiceRow / MetroSegmented

import 'package:flutter/material.dart';

const double kMetroBig = 20;
const double kMetroSmall = 4;

// ─────────────────────────────────────────────────────────────────────────────
// Page
// ─────────────────────────────────────────────────────────────────────────────

class MetroPage extends StatelessWidget {
  const MetroPage({
    super.key,
    required this.title,
    required this.children,
    this.maxWidth = 720,
  });

  final String title;
  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: CustomScrollView(
            slivers: [
              SliverAppBar.large(pinned: true, title: Text(title)),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 48),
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
// Section + automatic grouped corners
// ─────────────────────────────────────────────────────────────────────────────

class _MetroPos extends InheritedWidget {
  const _MetroPos({
    required this.index,
    required this.count,
    required super.child,
  });

  final int index;
  final int count;

  static _MetroPos? maybeOf(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<_MetroPos>();

  @override
  bool updateShouldNotify(_MetroPos old) =>
      old.index != index || old.count != count;
}

class MetroSection extends StatelessWidget {
  const MetroSection({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final n = children.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              title!,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        for (var i = 0; i < n; i++)
          _MetroPos(index: i, count: n, child: children[i]),
      ],
    );
  }
}

/// One rounded card. Reads its corner shape from the enclosing [MetroSection].
class MetroCard extends StatelessWidget {
  const MetroCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final pos = _MetroPos.maybeOf(context);
    final first = pos == null || pos.index == 0;
    final last = pos == null || pos.index == pos.count - 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        clipBehavior: Clip.hardEdge, // cheaper than antiAlias
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(first ? kMetroBig : kMetroSmall),
            bottom: Radius.circular(last ? kMetroBig : kMetroSmall),
          ),
        ),
        child: child,
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Rows
// ─────────────────────────────────────────────────────────────────────────────

const _pad = EdgeInsets.symmetric(horizontal: 20, vertical: 6);

class MetroRow extends StatelessWidget {
  const MetroRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.chevron = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MetroCard(
      child: ListTile(
        contentPadding: _pad,
        leading: Icon(icon, color: cs.onSurfaceVariant),
        title: Text(title),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: trailing ??
            (chevron
                ? Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant)
                : null),
        onTap: onTap,
      ),
    );
  }
}

class MetroSwitchRow extends StatelessWidget {
  const MetroSwitchRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return MetroCard(
      child: ListTile(
        contentPadding: _pad,
        leading: Icon(icon, color: cs.onSurfaceVariant),
        title: Text(title),
        subtitle: subtitle == null
            ? null
            : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Switch(value: value, onChanged: onChanged),
        onTap: () => onChanged(!value),
      ),
    );
  }
}

class MetroSliderRow extends StatelessWidget {
  const MetroSliderRow({
    super.key,
    required this.icon,
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
  });

  final IconData icon;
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
    return MetroCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
        child: Column(
          children: [
            Row(
              children: [
                Icon(icon, color: cs.onSurfaceVariant),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(title, style: theme.textTheme.bodyLarge),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(
                    valueLabel,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: cs.onSurfaceVariant),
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
      ),
    );
  }
}

/// Row that shows the current choice as its subtitle and opens a list
/// in a bottom sheet — replaces the heavy inline dropdowns.
class MetroChoiceRow<T> extends StatelessWidget {
  const MetroChoiceRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final IconData icon;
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
    return MetroCard(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(
          width: double.infinity,
          child: SegmentedButton<T>(
            showSelectedIcon: false,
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
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:nexa_player/shared/widgets/menus/nexa_action_menu.dart';

/// Descriptor for a single sort criterion in [NexaSortMenuButton].
class NexaSortOption<T> {
  const NexaSortOption({
    required this.value,
    required this.label,
    this.key,
  });

  final T value;
  final String label;
  final Key? key;
}

/// Reusable sort popup menu button displaying all sort criteria alongside an
/// ascending/descending directional indicator on the active option.
class NexaSortMenuButton<T> extends StatelessWidget {
  const NexaSortMenuButton({
    super.key,
    required this.selected,
    required this.ascending,
    required this.options,
    required this.onSelected,
    this.tooltip,
  });

  final T selected;
  final bool ascending;
  final List<NexaSortOption<T>> options;
  final ValueChanged<T> onSelected;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return NexaActionMenuButton<T>(
      icon: const Icon(Icons.sort_rounded),
      tooltip: tooltip,
      headerTitle: tooltip ?? 'Sort By',
      menuWidth: 210.0,
      onSelected: onSelected,
      options: [
        for (final option in options)
          NexaMenuOption<T>(
            key: option.key,
            value: option.value,
            label: option.label,
            icon: Icons.sort_rounded,
            isSelected: selected == option.value,
            trailing: selected == option.value
                ? Icon(
                    ascending
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  )
                : null,
          ),
      ],
    );
  }
}

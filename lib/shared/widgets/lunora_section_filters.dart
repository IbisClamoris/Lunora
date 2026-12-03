import 'package:flutter/material.dart';

import '../../core/theme/lunora_design.dart';

/// Единая горизонтальная полоса фильтров для разделов Lunora.
class LunoraSectionFilters extends StatelessWidget {
  const LunoraSectionFilters({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<(String, String)> items;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: items.map((item) {
          final isSelected = selected == item.$1;
          return Padding(
            padding: const EdgeInsets.only(right: LunoraSpace.xs),
            child: ChoiceChip(
              label: Text(item.$2),
              selected: isSelected,
              onSelected: (_) => onSelected(item.$1),
              selectedColor: colors.primaryContainer,
              backgroundColor: colors.surfaceContainerLow,
              side: BorderSide(
                color: isSelected ? colors.primary : colors.outlineVariant,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LunoraRadius.pill),
              ),
              labelStyle: TextStyle(
                color: isSelected
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              ),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          );
        }).toList(),
      ),
    );
  }
}

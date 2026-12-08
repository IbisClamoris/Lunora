import 'package:flutter/material.dart';

import '../../core/theme/lunora_design.dart';

/// Единое поле поиска для списковых разделов Lunora.
class LunoraSectionSearchField extends StatelessWidget {
  const LunoraSectionSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onCleared,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hintText,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                onPressed: () {
                  controller.clear();
                  onCleared?.call();
                  onChanged('');
                },
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        filled: true,
        fillColor: colors.surfaceContainerLow,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: LunoraSpace.md,
          vertical: LunoraSpace.sm,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LunoraRadius.md),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LunoraRadius.md),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LunoraRadius.md),
          borderSide: BorderSide(color: colors.primary, width: 1.4),
        ),
      ),
    );
  }
}

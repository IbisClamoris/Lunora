import 'package:flutter/material.dart';

import '../../core/theme/lunora_design.dart';

/// Consistent field geometry and states for section editors on every platform.
abstract final class LunoraSectionFieldDecoration {
  static InputDecoration apply(BuildContext context, InputDecoration base) {
    final colors = Theme.of(context).colorScheme;
    final shape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(LunoraRadius.md),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    return base.copyWith(
      filled: true,
      fillColor: colors.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: LunoraSpace.md,
        vertical: LunoraSpace.sm,
      ),
      border: shape,
      enabledBorder: shape,
      focusedBorder: shape.copyWith(
        borderSide: BorderSide(color: colors.primary, width: 1.4),
      ),
      errorBorder: shape.copyWith(
        borderSide: BorderSide(color: colors.error),
      ),
      focusedErrorBorder: shape.copyWith(
        borderSide: BorderSide(color: colors.error, width: 1.4),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/lunora_design.dart';

/// Единый стиль действий в шапках разделов на Windows и Android.
class LunoraSectionAction extends StatelessWidget {
  const LunoraSectionAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isAndroid = theme.platform == TargetPlatform.android;
    return Tooltip(
      message: tooltip ?? label,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          minimumSize: Size(0, isAndroid ? 48 : LunoraControlSize.standard),
          padding: EdgeInsets.symmetric(
            horizontal: isAndroid ? 12 : 13,
            vertical: isAndroid ? 8 : 9,
          ),
          visualDensity: isAndroid
              ? VisualDensity.standard
              : VisualDensity.compact,
          foregroundColor: colors.primary,
          backgroundColor: colors.surface.withValues(alpha: 0.55),
          side: BorderSide(color: colors.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LunoraRadius.md),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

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
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip ?? label,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, LunoraControlSize.standard),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          visualDensity: VisualDensity.compact,
          foregroundColor: colors.primary,
          backgroundColor: colors.surface.withValues(alpha: 0.55),
          side: BorderSide(color: colors.outlineVariant),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LunoraRadius.md),
          ),
          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/localization/lunora_localization.dart';

/// Consistent save action for editor app bars.
class LunoraSectionSaveAction extends StatelessWidget {
  const LunoraSectionSaveAction({
    super.key,
    required this.onPressed,
    this.isLoading = false,
    this.label,
  });

  final VoidCallback? onPressed;
  final bool isLoading;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: isLoading ? null : onPressed,
      icon: isLoading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.check_rounded),
      label: Text(label ?? LunoraLocalization.text('Сохранить', 'Save')),
    );
  }
}

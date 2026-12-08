import 'package:flutter/material.dart';

/// Shared surface for cards and panels inside Lunora sections.
class LunoraSectionSurface extends StatelessWidget {
  const LunoraSectionSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
    this.backgroundColor,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? colors.outlineVariant),
      ),
      child: child,
    );
  }
}

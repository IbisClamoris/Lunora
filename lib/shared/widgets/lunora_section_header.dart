import 'package:lunora/core/localization/lunora_localization.dart';
import 'package:flutter/material.dart';

/// Shared section title card with a dedicated compact layout for phones.
class LunoraSectionHeader extends StatelessWidget {
  const LunoraSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isAndroid = theme.platform == TargetPlatform.android;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final iconBox = Container(
          width: compact ? 42 : 48,
          height: compact ? 42 : 48,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(compact ? 13 : 16),
          ),
          child: Icon(icon, color: colors.onPrimaryContainer, size: compact ? 22 : 25),
        );

        final titleBlock = Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                LunoraLocalization.text('МОЁ ПРОСТРАНСТВО'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: compact ? 1.1 : 1.8,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                title,
                softWrap: true,
                style: (compact ? theme.textTheme.titleLarge : theme.textTheme.headlineSmall)
                    ?.copyWith(fontWeight: FontWeight.w700, height: 1.12),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                softWrap: true,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.3,
                ),
              ),
            ],
          ),
        );

        return Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 20,
            vertical: compact ? 14 : 17,
          ),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(compact ? 18 : 22),
            border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.65)),
            boxShadow: [
              BoxShadow(
                color: colors.shadow.withValues(alpha: 0.045),
                blurRadius: 20,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        iconBox,
                        const SizedBox(width: 12),
                        titleBlock,
                      ],
                    ),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: constraints.maxWidth - 56),
                          child: Theme(
                          data: theme.copyWith(
                            outlinedButtonTheme: OutlinedButtonThemeData(
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size(0, isAndroid ? 48 : 40),
                                padding: EdgeInsets.symmetric(horizontal: isAndroid ? 12 : 14),
                                visualDensity: isAndroid ? VisualDensity.standard : VisualDensity.compact,
                                foregroundColor: colors.primary,
                                backgroundColor: colors.surface.withValues(alpha: 0.55),
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                            filledButtonTheme: FilledButtonThemeData(
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size(0, isAndroid ? 48 : 40),
                                padding: EdgeInsets.symmetric(horizontal: isAndroid ? 12 : 14),
                                visualDensity: isAndroid ? VisualDensity.standard : VisualDensity.compact,
                                foregroundColor: colors.primary,
                                backgroundColor: colors.surface.withValues(alpha: 0.55),
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                            iconButtonTheme: IconButtonThemeData(
                              style: IconButton.styleFrom(
                                minimumSize: Size(isAndroid ? 48 : 40, isAndroid ? 48 : 40),
                                maximumSize: Size(isAndroid ? 48 : 40, isAndroid ? 48 : 40),
                                foregroundColor: colors.primary,
                                backgroundColor: colors.surface.withValues(alpha: 0.55),
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.end,
                            runAlignment: WrapAlignment.end,
                            children: actions,
                          ),
                        ),
                        ),
                      ),
                    ],
                  ],
                )
              : Row(
                  children: [
                    iconBox,
                    const SizedBox(width: 15),
                    titleBlock,
                    if (actions.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.58),
                        child: Theme(
                          data: theme.copyWith(
                            outlinedButtonTheme: OutlinedButtonThemeData(
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size(0, isAndroid ? 48 : 40),
                                padding: EdgeInsets.symmetric(horizontal: isAndroid ? 12 : 14),
                                visualDensity: isAndroid ? VisualDensity.standard : VisualDensity.compact,
                                foregroundColor: colors.primary,
                                backgroundColor: colors.surface.withValues(alpha: 0.55),
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                            filledButtonTheme: FilledButtonThemeData(
                              style: OutlinedButton.styleFrom(
                                minimumSize: Size(0, isAndroid ? 48 : 40),
                                padding: EdgeInsets.symmetric(horizontal: isAndroid ? 12 : 14),
                                visualDensity: isAndroid ? VisualDensity.standard : VisualDensity.compact,
                                foregroundColor: colors.primary,
                                backgroundColor: colors.surface.withValues(alpha: 0.55),
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                            iconButtonTheme: IconButtonThemeData(
                              style: IconButton.styleFrom(
                                minimumSize: Size(isAndroid ? 48 : 40, isAndroid ? 48 : 40),
                                maximumSize: Size(isAndroid ? 48 : 40, isAndroid ? 48 : 40),
                                foregroundColor: colors.primary,
                                backgroundColor: colors.surface.withValues(alpha: 0.55),
                                side: BorderSide(color: colors.outlineVariant),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.end,
                            runAlignment: WrapAlignment.end,
                            children: actions,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';

/// Shared, role-based toolbar used by collection and library sections.
///
/// The layout is intentionally split into two stable rows:
/// 1. Search on the left, secondary actions on the right.
/// 2. Filters on the left, sorting on the right.
/// On narrow screens the same order is preserved vertically.
class LunoraSectionToolbar extends StatelessWidget {
  const LunoraSectionToolbar({
    super.key,
    this.search,
    this.filters = const [],
    this.sorting,
    this.actions = const [],
    this.rowSpacing = 10,
    this.columnSpacing = 10,
  });

  final Widget? search;
  final List<Widget> filters;
  final Widget? sorting;
  final List<Widget> actions;
  final double rowSpacing;
  final double columnSpacing;

  @override
  Widget build(BuildContext context) {
    final hasTopRow = search != null || actions.isNotEmpty;
    final hasBottomRow = filters.isNotEmpty || sorting != null;
    if (!hasTopRow && !hasBottomRow) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 680;
        final actionGroup = Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: compact ? WrapAlignment.start : WrapAlignment.end,
          children: actions,
        );
        final filterGroup = Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.start,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: filters,
        );

        Widget top;
        if (compact) {
          top = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (search != null) search!,
              if (search != null && actions.isNotEmpty)
                SizedBox(height: columnSpacing),
              if (actions.isNotEmpty) actionGroup,
            ],
          );
        } else {
          top = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (search != null) Expanded(child: search!),
              if (search != null && actions.isNotEmpty)
                SizedBox(width: rowSpacing),
              if (actions.isNotEmpty) Flexible(child: actionGroup),
            ],
          );
        }

        Widget bottom;
        if (compact) {
          bottom = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (filters.isNotEmpty) filterGroup,
              if (filters.isNotEmpty && sorting != null)
                SizedBox(height: columnSpacing),
              if (sorting != null) Align(
                alignment: Alignment.centerLeft,
                child: sorting!,
              ),
            ],
          );
        } else {
          bottom = Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (filters.isNotEmpty) Expanded(child: filterGroup),
              if (filters.isNotEmpty && sorting != null)
                SizedBox(width: rowSpacing),
              if (sorting != null) sorting!,
            ],
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasTopRow) top,
            if (hasTopRow && hasBottomRow) SizedBox(height: columnSpacing),
            if (hasBottomRow) bottom,
          ],
        );
      },
    );
  }
}

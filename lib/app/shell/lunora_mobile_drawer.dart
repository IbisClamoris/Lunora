import 'package:flutter/material.dart';

import '../../core/localization/lunora_localization.dart';
import '../../core/theme/app_theme.dart';
import '../config/menu_entries.dart';

/// A compact mobile-only drawer. It deliberately avoids the animated desktop
/// sidebar and its image/SVG asset loading path.
class LunoraMobileDrawer extends StatelessWidget {
  const LunoraMobileDrawer({
    super.key,
    required this.selectedIndex,
    required this.visibleIndices,
    required this.onSelect,
    required this.onClose,
  });

  final int selectedIndex;
  final List<int> visibleIndices;
  final ValueChanged<int> onSelect;
  final VoidCallback onClose;

  static const _englishTitles = <String>[
    'Home', 'Calendar', 'Notifications', 'Shopping list', 'My planner',
    'Study planner', 'Finances', 'Knowledge base', 'Diary', 'Diary gallery',
    'My books', 'Movies & series', 'Recipe book', 'Wishlist', 'Habits',
    'Collections', 'Settings',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    final indices = visibleIndices.isEmpty
        ? List<int>.generate(menuEntries.length, (index) => index)
        : visibleIndices;
    final english = LunoraLocalization.isEnglish;

    return Material(
      color: palette.sidebar,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Icon(Icons.nightlight_round, color: palette.accent, size: 25),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lunora', style: TextStyle(color: palette.text, fontSize: 19, fontWeight: FontWeight.w800)),
                        Text(
                          LunoraLocalization.text('твой личный мир', 'your personal world'),
                          style: TextStyle(color: palette.secondary, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: LunoraLocalization.text('Закрыть меню', 'Close menu'),
                    onPressed: onClose,
                    icon: Icon(Icons.close_rounded, color: palette.secondary),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  LunoraLocalization.text('ТВОИ ПРОСТРАНСТВА', 'YOUR SPACES'),
                  style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.4),
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                itemCount: indices.length,
                itemBuilder: (context, itemIndex) {
                  final index = indices[itemIndex];
                  if (index < 0 || index >= menuEntries.length) {
                    return const SizedBox.shrink();
                  }
                  final entry = menuEntries[index];
                  final selected = index == selectedIndex;
                  final title = english ? _englishTitles[index] : entry.title;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: selected ? palette.sidebarSelected : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        leading: Icon(entry.icon, color: selected ? palette.accent : palette.secondary),
                        title: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? palette.text : palette.secondary,
                            fontSize: 13,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                        trailing: selected ? Icon(Icons.circle, size: 7, color: palette.accent) : null,
                        onTap: () {
                          onClose();
                          onSelect(index);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Row(
                children: [
                  Icon(Icons.tune_rounded, size: 16, color: palette.secondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      LunoraLocalization.text('Разделы настраиваются в параметрах', 'Manage sections in Settings'),
                      style: TextStyle(color: palette.secondary, fontSize: 10),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

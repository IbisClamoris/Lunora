import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/platform/android_update_service.dart';
import '../../core/settings/settings_service.dart';
import '../../shared/widgets/lunora_theme_backdrop.dart';

import '../../core/navigation/lunora_navigation.dart';
import '../../core/localization/lunora_localization.dart';
import '../../core/theme/app_theme.dart';
import '../config/menu_entries.dart';
import '../pages/android_settings_page.dart';

import '../../features/calendar/pages/calendar_page.dart';
import '../../features/notifications/pages/notifications_page.dart';
import '../../features/shopping/pages/shopping_page.dart';
import '../../features/planner/pages/planner_page.dart';
import '../../features/study/pages/study_page.dart';
import '../../features/finance/pages/finance_page.dart';
import '../../features/knowledge/pages/knowledge_page.dart';
import '../../features/diary/pages/diary_page.dart';
import '../../features/diary/pages/diary_gallery_page.dart';
import '../../features/books/pages/books_page.dart';
import '../../features/movies/pages/movies_page.dart';
import '../../features/recipes/pages/recipes_page.dart';
import '../../features/wishlist/pages/wishlist_page.dart';
import '../../features/habits/pages/habits_page.dart';
import '../../features/collections/pages/collections_page.dart';

class LunoraAndroidHome extends StatefulWidget {
  const LunoraAndroidHome({super.key});

  @override
  State<LunoraAndroidHome> createState() => _LunoraAndroidHomeState();
}

class _LunoraAndroidHomeState extends State<LunoraAndroidHome> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  LunoraSection _section = LunoraSection.home;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdatesOnLaunch());
  }

  Future<void> _checkForUpdatesOnLaunch() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      const key = 'android_update_last_check';
      final last = preferences.getInt(key) ?? 0;
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - last < const Duration(hours: 12).inMilliseconds) return;
      final update = await AndroidUpdateService.instance.checkForUpdate();
      // Persist only after a successful GitHub response. A network error must
      // not suppress the next automatic check for another 12 hours.
      await preferences.setInt(key, DateTime.now().millisecondsSinceEpoch);
      if (!mounted || update == null) return;
      final install = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(LunoraLocalization.text('Доступно обновление Lunora', 'Lunora update available')),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(LunoraLocalization.text('Доступна версия ${update.version}. Перед установкой будет создана резервная копия данных.', 'Version ${update.version} is available. A backup will be created before installation.')),
                if (update.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(LunoraLocalization.text('Что нового', 'What’s new'), style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  Text(update.notes),
                ],
                const SizedBox(height: 12),
                Text(LunoraLocalization.text('Android попросит подтвердить установку.', 'Android will ask you to confirm the installation.')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(LunoraLocalization.text('Позже', 'Later'))),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(LunoraLocalization.text('Скачать и установить', 'Download and install'))),
          ],
        ),
      );
      if (install == true && mounted) {
        await AndroidUpdateService.instance.downloadVerifyBackupAndInstall(update);
      }
    } catch (error) {
      debugPrint('Automatic Android update check failed: $error');
    }
  }

  void _open(int index) {
    if (index < 0 || index >= LunoraSection.values.length) return;
    final target = LunoraSection.values[index];
    if (target != LunoraSection.home &&
        target != LunoraSection.settings &&
        !SettingsService.instance.settings.isSectionEnabled(target.name)) {
      return;
    }
    setState(() => _section = target);
    Navigator.of(context).maybePop();
  }

  Widget _page() {
    return switch (_section) {
      LunoraSection.home => _AndroidDashboard(onOpen: _open),
      LunoraSection.settings => const AndroidSettingsPage(),
      LunoraSection.calendar => const CalendarPage(),
      LunoraSection.notifications => const NotificationsPage(),
      LunoraSection.shoppingList => const ShoppingPage(),
      LunoraSection.planner => const PlannerPage(),
      LunoraSection.studyPlanner => const StudyPage(),
      LunoraSection.finances => const FinancePage(),
      LunoraSection.knowledgeBase => const KnowledgePage(),
      LunoraSection.diary => const DiaryPage(),
      LunoraSection.diaryGallery => const DiaryGalleryPage(),
      LunoraSection.books => const BooksPage(),
      LunoraSection.movies => const MoviesPage(),
      LunoraSection.recipes => const RecipesPage(),
      LunoraSection.wishlist => const WishlistPage(),
      LunoraSection.habits => const HabitsPage(),
      LunoraSection.collections => const CollectionsPage(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: palette.background,
      drawer: Drawer(
        width: 304,
        backgroundColor: palette.sidebar,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 20),
                child: Row(
                  children: [
                    Icon(Icons.nightlight_round, color: palette.accent, size: 30),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('Lunora', style: TextStyle(color: palette.text, fontSize: 21, fontWeight: FontWeight.w700)),
                    ),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedBuilder(
                  animation: SettingsService.instance,
                  builder: (context, _) {
                    final visibleEntries = menuEntries.asMap().entries.where((item) {
                      final section = LunoraSection.values[item.key];
                      return section == LunoraSection.home ||
                          section == LunoraSection.settings ||
                          SettingsService.instance.settings.isSectionEnabled(section.name);
                    }).toList();
                    return ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: visibleEntries.length,
                      itemBuilder: (context, index) {
                        final item = visibleEntries[index];
                        final sectionIndex = item.key;
                        final entry = item.value;
                        final selected = _section.index == sectionIndex;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: ListTile(
                            selected: selected,
                            selectedTileColor: palette.sidebarSelected,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            leading: Icon(entry.icon, color: selected ? palette.accent : palette.secondary),
                            title: Text(LunoraLocalization.text(entry.title), style: TextStyle(color: selected ? palette.text : palette.secondary, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
                            onTap: () => _open(sectionIndex),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 62,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: LunoraLocalization.text('Открыть меню', 'Open menu'),
                      onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                      icon: Icon(Icons.menu_rounded, color: palette.text),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _section == LunoraSection.home ? 'Lunora' : LunoraLocalization.text(menuEntries[_section.index].title),
                        style: TextStyle(color: palette.text, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: LunoraLocalization.text('Главная', 'Home'),
                      onPressed: () => setState(() => _section = LunoraSection.home),
                      icon: Icon(Icons.home_outlined, color: palette.secondary),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: LunoraThemeBackdrop(
                opacity: 0.18,
                enabled: SettingsService.instance.settings.botanicalDecorations,
                showDivider: true,
                child: _page(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AndroidDashboard extends StatelessWidget {
  const _AndroidDashboard({required this.onOpen});
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    final now = DateTime.now();
    final date = DateFormat('EEEE, d MMMM', LunoraLocalization.languageCode == 'en' ? 'en_US' : 'ru_RU').format(now);
    final quick = <int>[1, 4, 8, 10, 11, 12, 13, 14];
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
      children: [
        Text(LunoraLocalization.text('ТВОЁ ПРОСТРАНСТВО', 'YOUR SPACE'), style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.5)),
        const SizedBox(height: 8),
        Text(date[0].toUpperCase() + date.substring(1), style: TextStyle(color: palette.text, fontSize: 25, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: palette.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: palette.border)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(LunoraLocalization.text('ТВОЙ ДЕНЬ', 'YOUR DAY'), style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
              const SizedBox(height: 14),
              Row(
                children: [
                  _Stat(label: LunoraLocalization.text('Запланировано', 'Planned'), value: '—', palette: palette),
                  _Stat(label: LunoraLocalization.text('В процессе', 'In progress'), value: '—', palette: palette),
                  _Stat(label: LunoraLocalization.text('Завершено', 'Completed'), value: '—', palette: palette),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(LunoraLocalization.text('БЫСТРЫЙ ДОСТУП', 'QUICK ACCESS'), style: TextStyle(color: palette.secondary, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.2)),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: quick.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.7),
          itemBuilder: (context, i) {
            final index = quick[i];
            final entry = menuEntries[index];
            return Material(
              color: palette.surface,
              borderRadius: BorderRadius.circular(15),
              child: InkWell(
                borderRadius: BorderRadius.circular(15),
                onTap: () => onOpen(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(entry.icon, color: palette.accent, size: 19),
                      const SizedBox(width: 9),
                      Expanded(child: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.text, fontSize: 12, fontWeight: FontWeight.w600))),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [palette.sidebarSelected, palette.surface]),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.auto_awesome, color: palette.accent),
              const SizedBox(height: 12),
              Text(LunoraLocalization.text('Маленькие шаги тоже ведут к большим переменам.', 'Small steps still lead to big changes.'), style: TextStyle(color: palette.text, fontSize: 17, height: 1.4, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(LunoraLocalization.text('МЫСЛЬ ДНЯ', 'THOUGHT OF THE DAY'), style: TextStyle(color: palette.secondary, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.palette});
  final String label;
  final String value;
  final LunoraPalette palette;
  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: TextStyle(color: palette.text, fontSize: 24, fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(label, maxLines: 2, style: TextStyle(color: palette.secondary, fontSize: 10)),
      ],
    ),
  );
}

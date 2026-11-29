import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/localization/lunora_localization.dart';
import '../../core/tasks/models/task.dart';
import '../../core/tasks/repositories/task_repository.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/lunora_design.dart';
import '../../core/theme/lunora_theme_assets.dart';
import '../../core/settings/settings_service.dart';

import '../../shared/widgets/lunora_visuals.dart';
import '../../shared/widgets/lunora_theme_decoration.dart';

import '../../features/books/models/book_entry.dart';
import '../../features/books/repositories/book_repository.dart';

import '../../features/diary/models/diary_entry.dart';
import '../../features/diary/repositories/diary_repository.dart';
import '../../features/diary/pages/diary_preview_page.dart';

import '../../features/finance/models/finance_models.dart';
import '../../features/finance/repositories/finance_repository.dart';

import '../../features/shopping/models/shopping_item.dart';
import '../../features/shopping/repositories/shopping_repository.dart';
import '../../features/habits/models/habit_entry.dart';
import '../../features/habits/repositories/habit_repository.dart';
import '../../features/collections/models/collection_entry.dart';
import '../../features/collections/repositories/collection_repository.dart';
import '../../features/movies/models/movie_entry.dart';
import '../../features/movies/repositories/movie_repository.dart';
import '../../features/recipes/models/recipe_entry.dart';
import '../../features/recipes/repositories/recipe_repository.dart';
import '../../features/wishlist/models/wishlist_entry.dart';
import '../../features/wishlist/repositories/wishlist_repository.dart';

class LunoraDashboard extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  final VoidCallback onCreatePlannerNote;
  final VoidCallback onCreateDiaryEntry;
  final VoidCallback onCreateShoppingItem;
  final VoidCallback onCreateRecipe;
  final VoidCallback onOpenShopping;
  final VoidCallback onOpenDebts;

  const LunoraDashboard({
    super.key,
    required this.onNavigate,
    required this.onCreatePlannerNote,
    required this.onCreateDiaryEntry,
    required this.onCreateShoppingItem,
    required this.onCreateRecipe,
    required this.onOpenShopping,
    required this.onOpenDebts,
  });

  @override
  State<LunoraDashboard> createState() => _LunoraDashboardState();
}

class _LunoraDashboardState extends State<LunoraDashboard> {
  bool _loading = true;
  bool _layoutEditing = false;
  String? _error;

  List<Task> _tasks = [];
  List<DiaryEntry> _diaryEntries = [];
  List<BookEntry> _readingBooks = [];
  List<ShoppingItem> _shoppingItems = [];
  List<FinanceDebt> _activeDebts = [];
  List<HabitEntry> _habits = [];
  List<CollectionEntry> _collections = [];
  List<MovieEntry> _watchingMovies = [];
  List<RecipeEntry> _recipes = [];
  List<WishlistEntry> _wishlist = [];

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.';

  Future<void> _openDiaryEntry(DiaryEntry entry) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => DiaryPreviewPage(entry: entry)),
    );

    if (mounted) {
      await _loadDashboard();
    }
  }

  Future<void> _loadDashboard() async {
    try {
      final results = await Future.wait<dynamic>([
        TaskRepository.instance.getAll(),
        DiaryRepository.instance.getAll(),
        BookRepository.instance.getByStatus('reading'),
        ShoppingRepository.instance.getAll(isPurchased: false),
        FinanceRepository.instance.getDebts(status: FinanceDebtStatus.active),
        HabitRepository.instance.getAll(),
        CollectionRepository.instance.getAll(),
        MovieRepository.instance.getByStatus('watching'),
        RecipeRepository().getAll(),
        WishlistRepository().getAll(isPurchased: false),
      ]);

      if (!mounted) return;

      setState(() {
        _tasks = results[0] as List<Task>;
        _diaryEntries = results[1] as List<DiaryEntry>;
        _readingBooks = results[2] as List<BookEntry>;
        _shoppingItems = results[3] as List<ShoppingItem>;
        _activeDebts = results[4] as List<FinanceDebt>;
        _habits = results[5] as List<HabitEntry>;
        _collections = results[6] as List<CollectionEntry>;
        _watchingMovies = results[7] as List<MovieEntry>;
        _recipes = results[8] as List<RecipeEntry>;
        _wishlist = results[9] as List<WishlistEntry>;

        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  bool _isSameDay(DateTime? date, DateTime day) {
    return date != null &&
        date.year == day.year &&
        date.month == day.month &&
        date.day == day.day;
  }

  List<Task> get _todayTasks {
    final result = _tasks.where((task) {
      return _isSameDay(task.dueDate, _today) &&
          task.status != TaskStatus.completed &&
          task.status != TaskStatus.cancelled;
    }).toList();

    result.sort(
      (a, b) => (a.dueTimeMinutes ?? 1440).compareTo(b.dueTimeMinutes ?? 1440),
    );

    return result;
  }

  List<Task> get _overdueTasks {
    return _tasks.where((task) => task.isOverdue).toList();
  }

  int get _completedToday {
    return _tasks.where((task) {
      return task.status == TaskStatus.completed &&
          _isSameDay(task.completedAt, _today);
    }).length;
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    final english = LunoraLocalization.isEnglish;
    if (hour >= 5 && hour < 12) return english ? 'Good morning' : 'Доброе утро';
    if (hour >= 12 && hour < 18) {
      return english ? 'Good afternoon' : 'Добрый день';
    }
    if (hour >= 18 && hour < 23) {
      return english ? 'Good evening' : 'Добрый вечер';
    }
    return english ? 'Good night' : 'Доброй ночи';
  }

  String _dateLabel() {
    final locale = LunoraLocalization.isEnglish ? 'en_US' : 'ru_RU';
    final value = DateFormat('EEEE, d MMMM', locale).format(DateTime.now());
    return value[0].toUpperCase() + value.substring(1);
  }

  List<String> _normalizedWidgetOrder(List<String> stored) {
    const defaults = [
      'overview', 'agenda', 'inProgress', 'reminders', 'quickActions', 'thought',
      'habits', 'reading', 'movies', 'collections', 'finance',
      'recipes', 'wishlist', 'diary', 'shopping',
    ];
    final result = stored.where(defaults.contains).toSet().toList();
    for (final id in defaults) {
      if (!result.contains(id)) result.add(id);
    }
    return result;
  }

  String _widgetTitle(String id, bool english) => switch (id) {
        'overview' => english ? 'Daily overview' : 'Сводка дня',
        'agenda' => english ? 'Today’s plan' : 'План на сегодня',
        'inProgress' => english ? 'In progress' : 'Сейчас в процессе',
        'reminders' => english ? 'Small reminders' : 'Небольшие напоминания',
        'quickActions' => english ? 'Quick actions' : 'Быстрые действия',
        'thought' => english ? 'Daily thought' : 'Мысль дня',
        'habits' => english ? 'Habits' : 'Привычки',
        'reading' => english ? 'Reading now' : 'Сейчас читаю',
        'movies' => english ? 'Watching now' : 'Сейчас смотрю',
        'collections' => english ? 'Collections' : 'Коллекции',
        'finance' => english ? 'Finances' : 'Финансы',
        'recipes' => english ? 'Recipes' : 'Рецепты',
        'wishlist' => english ? 'Wishlist' : 'Вишлист',
        'diary' => english ? 'Diary' : 'Дневник',
        'shopping' => english ? 'Shopping list' : 'Список покупок',
        _ => id,
      };

  Future<void> _customizeDashboard() async {
    final settings = SettingsService.instance.settings;
    final order = _normalizedWidgetOrder(settings.dashboardWidgetOrder);
    final visibility = <String, bool>{
      for (final id in order)
        id: settings.dashboardWidgetVisibility[id] ?? true,
    };
    final english = LunoraLocalization.isEnglish;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(english ? 'Customize home page' : 'Настроить главную'),
          content: SizedBox(
            width: 470,
            height: 430,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  english
                      ? 'Choose which blocks to show and drag them into your preferred order.'
                      : 'Выбери нужные блоки и перетащи их в удобном порядке.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: ReorderableListView.builder(
                    itemCount: order.length,
                    onReorder: (oldIndex, newIndex) {
                      setDialogState(() {
                        if (newIndex > oldIndex) newIndex--;
                        final item = order.removeAt(oldIndex);
                        order.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final id = order[index];
                      return ListTile(
                        key: ValueKey(id),
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                          value: visibility[id] ?? true,
                          onChanged: (value) => setDialogState(
                            () => visibility[id] = value ?? true,
                          ),
                        ),
                        title: Text(_widgetTitle(id, english)),
                        trailing: ReorderableDragStartListener(
                          index: index,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle_rounded),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(english ? 'Cancel' : 'Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(english ? 'Save' : 'Сохранить'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !mounted) return;
    try {
      await SettingsService.instance.update(
        SettingsService.instance.settings.copyWith(
          dashboardWidgetOrder: List<String>.from(order),
          dashboardWidgetVisibility: Map<String, bool>.from(visibility),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(english
                ? 'Could not save home page layout: $error'
                : 'Не удалось сохранить главную страницу: $error'),
          ),
        );
      }
    }
  }

  Future<void> _moveWidget(String draggedId, String targetId) async {
    if (draggedId == targetId) return;
    final settings = SettingsService.instance.settings;
    final order = _normalizedWidgetOrder(settings.dashboardWidgetOrder);
    final from = order.indexOf(draggedId);
    final to = order.indexOf(targetId);
    if (from < 0 || to < 0) return;
    final moved = order.removeAt(from);
    final insertionIndex = from < to ? to - 1 : to;
    order.insert(insertionIndex, moved);
    final columns = Map<String, int>.from(settings.dashboardWidgetColumns);
    for (var index = 0; index < order.length; index++) {
      columns.putIfAbsent(order[index], () => index % 2);
    }
    columns[draggedId] = columns[targetId] ?? (to % 2);
    await SettingsService.instance.update(
      settings.copyWith(
        dashboardWidgetOrder: List<String>.from(order),
        dashboardWidgetColumns: columns,
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _moveWidgetToColumn(String draggedId, int column) async {
    final settings = SettingsService.instance.settings;
    final order = _normalizedWidgetOrder(settings.dashboardWidgetOrder);
    final columns = Map<String, int>.from(settings.dashboardWidgetColumns);
    for (var index = 0; index < order.length; index++) {
      columns.putIfAbsent(order[index], () => index % 2);
    }
    columns[draggedId] = column;
    await SettingsService.instance.update(
      settings.copyWith(dashboardWidgetColumns: columns),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    final settings = SettingsService.instance.settings;
    final order = _normalizedWidgetOrder(settings.dashboardWidgetOrder);
    final visibility = settings.dashboardWidgetVisibility;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 760;
        if (compact) {
          return RefreshIndicator(
            onRefresh: _loadDashboard,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
              children: [
                Text(
                  _greeting(),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: palette.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(_dateLabel(), style: TextStyle(color: palette.secondary)),
                const SizedBox(height: 20),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.65,
                  children: [
                    _MobileDashboardStat(title: LunoraLocalization.text('На сегодня', 'Today'), value: _todayTasks.length, icon: Icons.today_outlined, tint: palette.accentSoft),
                    _MobileDashboardStat(title: LunoraLocalization.text('Просрочено', 'Overdue'), value: _overdueTasks.length, icon: Icons.schedule_rounded, tint: palette.rose),
                    _MobileDashboardStat(title: LunoraLocalization.text('Выполнено сегодня', 'Completed today'), value: _completedToday, icon: Icons.check_circle_outline_rounded, tint: palette.lavender),
                    _MobileDashboardStat(title: LunoraLocalization.text('Покупки', 'Shopping'), value: _shoppingItems.length, icon: Icons.shopping_basket_outlined, tint: palette.sagePanel),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  LunoraLocalization.text('Быстрые действия', 'Quick actions'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: palette.text, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _MobileDashboardAction(label: LunoraLocalization.text('Запись в планер', 'Planner note'), icon: Icons.edit_calendar_outlined, onTap: widget.onCreatePlannerNote),
                    _MobileDashboardAction(label: LunoraLocalization.text('Дневник', 'Diary entry'), icon: Icons.book_outlined, onTap: widget.onCreateDiaryEntry),
                    _MobileDashboardAction(label: LunoraLocalization.text('Покупка', 'Shopping item'), icon: Icons.add_shopping_cart_outlined, onTap: widget.onCreateShoppingItem),
                    _MobileDashboardAction(label: LunoraLocalization.text('Рецепт', 'New recipe'), icon: Icons.restaurant_menu_outlined, onTap: widget.onCreateRecipe),
                    _MobileDashboardAction(label: LunoraLocalization.text('Задачи', 'Tasks'), icon: Icons.checklist_rounded, onTap: () => widget.onNavigate(1)),
                    _MobileDashboardAction(label: LunoraLocalization.text('Книги', 'Books'), icon: Icons.menu_book_outlined, onTap: () => widget.onNavigate(10)),
                  ],
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.spa_outlined, color: palette.accent),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          LunoraLocalization.text('Не обязательно успеть всё. Пусть сегодня найдётся место и для себя.', 'You do not have to do everything. Leave a little room for yourself today.'),
                          style: TextStyle(color: palette.text, height: 1.45),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
        final sections = <String, Widget>{
          'overview': _DailyOverview(
            todayCount: _todayTasks.length,
            overdueCount: _overdueTasks.length,
            completedCount: _completedToday,
            shoppingCount: _shoppingItems.length,
          ),
          'agenda': _TodayPanel(tasks: _todayTasks, overdue: _overdueTasks),
          'inProgress': _LifeInProgressPanel(
            readingBooks: _readingBooks,
            diaryEntries: _diaryEntries,
            shoppingItems: _shoppingItems,
            activeDebts: _activeDebts,
            onNavigate: widget.onNavigate,
            onOpenDiaryEntry: _openDiaryEntry,
            onOpenShopping: widget.onOpenShopping,
            onOpenDebts: widget.onOpenDebts,
            showInProgress: true,
          ),
          'reminders': _LifeInProgressPanel(
            readingBooks: _readingBooks,
            diaryEntries: _diaryEntries,
            shoppingItems: _shoppingItems,
            activeDebts: _activeDebts,
            onNavigate: widget.onNavigate,
            onOpenDiaryEntry: _openDiaryEntry,
            onOpenShopping: widget.onOpenShopping,
            onOpenDebts: widget.onOpenDebts,
            showInProgress: false,
          ),
          'quickActions': _QuickActions(
            onCreatePlannerNote: widget.onCreatePlannerNote,
            onCreateDiaryEntry: widget.onCreateDiaryEntry,
            onCreateShoppingItem: widget.onCreateShoppingItem,
            onCreateRecipe: widget.onCreateRecipe,
            onNavigate: widget.onNavigate,
          ),
          'thought': _DailyThought(
            color: palette.accentSoft,
            textColor: palette.text,
            accentColor: palette.accent,
          ),
          'habits': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Привычки', 'Habits'),
            subtitle: LunoraLocalization.text('Твои небольшие шаги каждый день', 'Small steps, every day'),
            icon: Icons.spa_outlined,
            items: _habits.take(4).map((habit) => _DashboardSummaryItem(
              title: habit.name,
              subtitle: LunoraLocalization.text('Цель: ${habit.targetPerWeek} раз в неделю', 'Target: ${habit.targetPerWeek} times a week'),
            )).toList(),
            emptyText: LunoraLocalization.text('Пока нет активных привычек', 'No active habits yet'),
            onOpen: () => widget.onNavigate(14),
          ),
          'reading': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Сейчас читаю', 'Reading now'),
            subtitle: LunoraLocalization.text('Книги, к которым хочется вернуться', 'Books to return to'),
            icon: Icons.menu_book_outlined,
            items: _readingBooks.take(4).map((book) => _DashboardSummaryItem(
              title: book.title,
              subtitle: book.pageCount == null ? LunoraLocalization.text('Читаю сейчас', 'Currently reading') : '${book.currentPage} / ${book.pageCount} ${LunoraLocalization.text('страниц', 'pages')}',
            )).toList(),
            emptyText: LunoraLocalization.text('Сейчас нет книг в процессе чтения', 'No books in progress'),
            onOpen: () => widget.onNavigate(10),
          ),
          'movies': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Сейчас смотрю', 'Watching now'),
            subtitle: LunoraLocalization.text('Фильмы и сериалы в процессе', 'Movies and series in progress'),
            icon: Icons.movie_outlined,
            items: _watchingMovies.take(4).map((movie) => _DashboardSummaryItem(
              title: movie.title,
              subtitle: movie.isSeries
                ? LunoraLocalization.text('Сезон ${movie.currentSeason}, серия ${movie.currentEpisode}', 'Season ${movie.currentSeason}, episode ${movie.currentEpisode}')
                : LunoraLocalization.text('Смотрю сейчас', 'Watching now'),
            )).toList(),
            emptyText: LunoraLocalization.text('Нет фильмов или сериалов в процессе', 'Nothing currently in progress'),
            onOpen: () => widget.onNavigate(11),
          ),
          'collections': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Коллекции', 'Collections'),
            subtitle: LunoraLocalization.text('Твои личные подборки', 'Your personal collections'),
            icon: Icons.collections_bookmark_outlined,
            items: _collections.take(4).map((collection) => _DashboardSummaryItem(
              title: collection.name,
              subtitle: LunoraLocalization.text('${collection.itemCount} элементов', '${collection.itemCount} items'),
            )).toList(),
            emptyText: LunoraLocalization.text('Коллекции пока не созданы', 'No collections yet'),
            onOpen: () => widget.onNavigate(15),
          ),
          'finance': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Финансы', 'Finances'),
            subtitle: LunoraLocalization.text('Активные обязательства', 'Active obligations'),
            icon: Icons.account_balance_wallet_outlined,
            items: _activeDebts.take(4).map((debt) => _DashboardSummaryItem(
              title: debt.name,
              subtitle: LunoraLocalization.text('Осталось: ${(debt.currentBalanceMinor / 100).toStringAsFixed(2)}', 'Remaining: ${(debt.currentBalanceMinor / 100).toStringAsFixed(2)}'),
            )).toList(),
            emptyText: LunoraLocalization.text('Нет активных задолженностей', 'No active debts'),
            onOpen: () => widget.onNavigate(6),
          ),
          'recipes': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Рецепты', 'Recipes'),
            subtitle: LunoraLocalization.text('Идеи для следующего приготовления', 'Ideas for your next meal'),
            icon: Icons.restaurant_menu_outlined,
            items: _recipes.take(4).map((recipe) => _DashboardSummaryItem(
              title: recipe.title,
              subtitle: recipe.category,
            )).toList(),
            emptyText: LunoraLocalization.text('В книге рецептов пока пусто', 'No recipes yet'),
            onOpen: () => widget.onNavigate(12),
          ),
          'wishlist': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Вишлист', 'Wishlist'),
            subtitle: LunoraLocalization.text('Желания, которые ждут своего часа', 'Things you hope to get'),
            icon: Icons.auto_awesome_outlined,
            items: _wishlist.take(4).map((wish) => _DashboardSummaryItem(
              title: wish.title,
              subtitle: wish.price == null ? wish.category : '${wish.price!.toStringAsFixed(2)} ${wish.currency}',
            )).toList(),
            emptyText: LunoraLocalization.text('Список желаний пока пуст', 'Your wishlist is empty'),
            onOpen: () => widget.onNavigate(13),
          ),
          'diary': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Дневник', 'Diary'),
            subtitle: LunoraLocalization.text('Последние записи', 'Recent entries'),
            icon: Icons.edit_note_outlined,
            items: ([..._diaryEntries]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt)))
              .take(4).map((entry) => _DashboardSummaryItem(
                title: entry.title.isEmpty ? LunoraLocalization.text('Запись без названия', 'Untitled entry') : entry.title,
                subtitle: _shortDate(entry.entryDate),
              )).toList(),
            emptyText: LunoraLocalization.text('Дневник пока пуст', 'No diary entries yet'),
            onOpen: () => widget.onNavigate(8),
          ),
          'shopping': _DashboardSummaryPanel(
            title: LunoraLocalization.text('Список покупок', 'Shopping list'),
            subtitle: LunoraLocalization.text('То, что ещё нужно купить', 'Things still to buy'),
            icon: Icons.shopping_basket_outlined,
            items: _shoppingItems.take(4).map((item) => _DashboardSummaryItem(
              title: item.title,
              subtitle: item.quantity == null ? LunoraLocalization.text('Ожидает покупки', 'To buy') : '${item.quantity} ${item.unit ?? ''}'.trim(),
            )).toList(),
            emptyText: LunoraLocalization.text('Список покупок пуст', 'Shopping list is empty'),
            onOpen: widget.onOpenShopping,
          ),
        };
        final tileWidth = compact
            ? constraints.maxWidth
            : (constraints.maxWidth - 18) / 2;
        final visibleIds = order.where((id) => visibility[id] ?? true).toList();
        final columns = settings.dashboardWidgetColumns;
        int columnOf(String id) => compact
            ? 0
            : (columns[id] ?? (order.indexOf(id) % 2)).clamp(0, 1);
        final leftIds = visibleIds.where((id) => columnOf(id) == 0).toList();
        final rightIds = visibleIds.where((id) => columnOf(id) == 1).toList();
        final blocks = <String, Widget>{
          for (final id in visibleIds)
            id: SizedBox(
              key: ValueKey('dashboard-$id'),
              width: tileWidth,
              child: DragTarget<String>(
                onWillAcceptWithDetails: (details) =>
                    _layoutEditing && details.data != id,
                onAcceptWithDetails: (details) =>
                    _moveWidget(details.data, id),
                builder: (context, candidates, rejected) {
                  final card = sections[id]!;
                  final highlighted = candidates.isNotEmpty;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(LunoraRadius.lg),
                      border: _layoutEditing
                          ? Border.all(
                              color: highlighted ? palette.accent : palette.accent.withValues(alpha: 0.35),
                              width: highlighted ? 2 : 1,
                            )
                          : null,
                    ),
                    child: Stack(
                      children: [
                        Padding(
                          padding: EdgeInsets.all(_layoutEditing ? 5 : 0),
                          child: card,
                        ),
                        if (_layoutEditing)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Draggable<String>(
                              data: id,
                              dragAnchorStrategy: pointerDragAnchorStrategy,
                              feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(
                                  width: tileWidth,
                                  child: Opacity(opacity: 0.9, child: card),
                                ),
                              ),
                              childWhenDragging: Icon(Icons.drag_indicator_rounded, color: palette.secondary.withValues(alpha: 0.35), size: 24),
                              child: MouseRegion(
                                cursor: SystemMouseCursors.grab,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: palette.accentSoft,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(Icons.drag_indicator_rounded, size: 20, color: palette.text),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
        };

        return RefreshIndicator(
          onRefresh: _loadDashboard,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(compact ? 18 : 30),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1280),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DashboardHeader(
                      greeting: _greeting(),
                      date: _dateLabel(),
                      onCalendar: () => widget.onNavigate(1),
                      onCustomize: _customizeDashboard,
                      layoutEditing: _layoutEditing,
                      onToggleLayout: () => setState(
                        () => _layoutEditing = !_layoutEditing,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null)
                      _ErrorPanel(message: _error!, onRetry: _loadDashboard)
                    else ...[
                      if (_layoutEditing)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Text(
                            LunoraLocalization.text(
                              'Перетаскивай блоки за значок ⠿. Можно менять порядок и переносить карточки между колонками.',
                              'Drag cards by the handle to reorder them or move them between columns.',
                            ),
                            style: TextStyle(color: palette.secondary, fontSize: 12),
                          ),
                        ),
                      SizedBox(
                        width: constraints.maxWidth,
                        child: compact
                            ? DragTarget<String>(
                                onWillAcceptWithDetails: (details) => _layoutEditing,
                                onAcceptWithDetails: (details) => _moveWidgetToColumn(details.data, 0),
                                builder: (context, candidates, child) => DecoratedBox(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: candidates.isNotEmpty
                                        ? Border.all(color: palette.accent, width: 2)
                                        : null,
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (var i = 0; i < leftIds.length; i++) ...[
                                        blocks[leftIds[i]]!,
                                        if (i != leftIds.length - 1) const SizedBox(height: 18),
                                      ],
                                    ],
                                  ),
                                ),
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: DragTarget<String>(
                                      onWillAcceptWithDetails: (details) => _layoutEditing,
                                      onAcceptWithDetails: (details) => _moveWidgetToColumn(details.data, 0),
                                      builder: (context, candidates, child) => DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(16),
                                          border: candidates.isNotEmpty
                                              ? Border.all(color: palette.accent, width: 2)
                                              : null,
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            for (var i = 0; i < leftIds.length; i++) ...[
                                              blocks[leftIds[i]]!,
                                              if (i != leftIds.length - 1) const SizedBox(height: 18),
                                            ],
                                            if (_layoutEditing && leftIds.isEmpty)
                                              const SizedBox(height: 90),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    child: DragTarget<String>(
                                      onWillAcceptWithDetails: (details) => _layoutEditing,
                                      onAcceptWithDetails: (details) => _moveWidgetToColumn(details.data, 1),
                                      builder: (context, candidates, child) => DecoratedBox(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(16),
                                          border: candidates.isNotEmpty
                                              ? Border.all(color: palette.accent, width: 2)
                                              : null,
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: [
                                            for (var i = 0; i < rightIds.length; i++) ...[
                                              blocks[rightIds[i]]!,
                                              if (i != rightIds.length - 1) const SizedBox(height: 18),
                                            ],
                                            if (_layoutEditing && rightIds.isEmpty)
                                              const SizedBox(height: 90),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ============================================================
// HEADER
// ============================================================

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.greeting,
    required this.date,
    required this.onCalendar,
    required this.onCustomize,
    required this.layoutEditing,
    required this.onToggleLayout,
  });

  final String greeting;
  final String date;
  final VoidCallback onCalendar;
  final VoidCallback onCustomize;
  final bool layoutEditing;
  final VoidCallback onToggleLayout;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return LunoraPaperSurface(
      padding: const EdgeInsets.fromLTRB(26, 24, 24, 22),
      borderRadius: LunoraRadius.xl,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: TextStyle(
                    color: p.secondary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  LunoraLocalization.text(
                    LunoraLocalization.text('Твой день в Lunora', 'Your day in Lunora'),
                    'Your day in Lunora',
                  ),
                  style: TextStyle(
                    color: p.text,
                    fontSize: 29,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 6),
                Text(date, style: TextStyle(color: p.secondary, fontSize: 13)),
                const SizedBox(height: 10),
                const SizedBox(
                  width: 300,
                  child: LunoraThemeDivider(
                    height: 24,
                    opacity: 0.8,
                    horizontalPadding: 0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            tooltip: layoutEditing
                ? LunoraLocalization.text('Завершить настройку', 'Finish arranging')
                : LunoraLocalization.text('Переместить блоки', 'Arrange blocks'),
            onPressed: onToggleLayout,
            icon: Icon(
              layoutEditing ? Icons.check_rounded : Icons.open_with_rounded,
            ),
          ),
          IconButton(
            tooltip: LunoraLocalization.text('Настроить главную', 'Customize home page'),
            onPressed: onCustomize,
            icon: const Icon(Icons.dashboard_customize_outlined),
          ),
          FilledButton.icon(
            onPressed: onCalendar,
            icon: const Icon(Icons.calendar_month_outlined, size: 18),
            label: Text(LunoraLocalization.text('Календарь')),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DAILY OVERVIEW
// ============================================================

class _DailyOverview extends StatelessWidget {
  const _DailyOverview({
    required this.todayCount,
    required this.overdueCount,
    required this.completedCount,
    required this.shoppingCount,
  });

  final int todayCount;
  final int overdueCount;
  final int completedCount;
  final int shoppingCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth < 520 ? 2 : 4;
        final p = Theme.of(context).extension<LunoraPalette>()!;

        final cards = [
          _StatData(
            title: LunoraLocalization.text('На сегодня', 'Today'),
            value: '$todayCount',
            icon: Icons.today_outlined,
            color: p.sagePanel,
            assetPath: LunoraThemeAssets.icon(
              SettingsService.instance.settings.colorTheme,
              'calendar',
            ),
          ),
          _StatData(
            title: LunoraLocalization.text('Просрочено', 'Overdue'),
            value: '$overdueCount',
            icon: Icons.schedule_outlined,
            color: p.rose,
            assetPath: LunoraThemeAssets.icon(
              SettingsService.instance.settings.colorTheme,
              'reminder',
            ),
          ),
          _StatData(
            title: LunoraLocalization.text(
              LunoraLocalization.text('Выполнено сегодня', 'Completed today'),
              'Completed today',
            ),
            value: '$completedCount',
            icon: Icons.check_circle_outline,
            color: p.lavender,
            assetPath: LunoraThemeAssets.icon(
              SettingsService.instance.settings.colorTheme,
              'check',
            ),
          ),
          _StatData(
            title: LunoraLocalization.text(
              LunoraLocalization.text('В списке покупок', 'On your shopping list'),
              'On shopping list',
            ),
            value: '$shoppingCount',
            icon: Icons.shopping_basket_outlined,
            color: p.accentSoft,
            assetPath: LunoraThemeAssets.icon(
              SettingsService.instance.settings.colorTheme,
              'shopping',
            ),
          ),
        ];

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: cards.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 104,
          ),
          itemBuilder: (context, index) {
            return _StatCard(data: cards[index]);
          },
        );
      },
    );
  }
}

class _StatData {
  const _StatData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.assetPath,
  });

  final String title;
  final String value;
  final String? assetPath;
  final IconData icon;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});

  final _StatData data;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return Material(
      color: Colors.transparent,
      child: LunoraPaperSurface(
        borderRadius: LunoraRadius.lg,
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: data.color,
                borderRadius: BorderRadius.circular(13),
              ),
              child: data.assetPath == null
                  ? Icon(data.icon, color: p.text, size: 20)
                  : Padding(
                      padding: const EdgeInsets.all(10),
                      child: LunoraAssetIcon(data.assetPath!, size: 22),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    data.value,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    data.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.secondary, fontSize: 11),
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

// ============================================================
// TODAY PANEL
// ============================================================

class _TodayPanel extends StatelessWidget {
  const _TodayPanel({required this.tasks, required this.overdue});
  final List<Task> tasks;
  final List<Task> overdue;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return _Panel(
      title: LunoraLocalization.text('План на сегодня', "Today's plan"),
      subtitle: LunoraLocalization.text(
        'Ближайшие дела и то, что требует внимания',
        "Upcoming tasks and things that need attention",
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (overdue.isNotEmpty) ...[
            _InlineNotice(
              icon: Icons.warning_amber_rounded,
              text: LunoraLocalization.text('Просрочено: ${overdue.length}'),
              color: p.rose,
            ),
            const SizedBox(height: 10),
          ],
          if (tasks.isEmpty)
            _EmptyHint(
              icon: Icons.event_available_outlined,
              text: LunoraLocalization.text(
                'На сегодня пока ничего не запланировано. Можно выдохнуть или добавить новое дело.',
              ),
            )
          else
            ...tasks.take(6).map((task) => _TaskRow(task: task)),
          if (tasks.length > 6)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                LunoraLocalization.text(
                  LunoraLocalization.text('И ещё ${tasks.length - 6} дел в календаре'),
                ),
                style: TextStyle(color: p.secondary, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task});

  final Task task;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    final time = task.dueTimeMinutes == null
        ? LunoraLocalization.text('Весь день', 'All day')
        : '${(task.dueTimeMinutes! ~/ 60).toString().padLeft(2, '0')}:'
              '${(task.dueTimeMinutes! % 60).toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 38,
            decoration: BoxDecoration(
              color: task.isOverdue ? p.rose : p.accent,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(time, style: TextStyle(color: p.secondary, fontSize: 11)),
              ],
            ),
          ),
          Icon(Icons.circle_outlined, size: 17, color: p.secondary),
        ],
      ),
    );
  }
}

// ============================================================
// LIFE IN PROGRESS
// ============================================================

class _LifeInProgressPanel extends StatelessWidget {
  const _LifeInProgressPanel({
    required this.readingBooks,
    required this.diaryEntries,
    required this.shoppingItems,
    required this.activeDebts,
    required this.onNavigate,
    required this.onOpenDiaryEntry,
    required this.onOpenShopping,
    required this.onOpenDebts,
    required this.showInProgress,
  });

  final List<BookEntry> readingBooks;
  final List<DiaryEntry> diaryEntries;
  final List<ShoppingItem> shoppingItems;
  final List<FinanceDebt> activeDebts;
  final ValueChanged<int> onNavigate;
  final ValueChanged<DiaryEntry> onOpenDiaryEntry;
  final VoidCallback onOpenShopping;
  final VoidCallback onOpenDebts;
  final bool showInProgress;

  @override
  Widget build(BuildContext context) {
    final latestDiary = [...diaryEntries]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    if (showInProgress) {
      return _Panel(
        title: LunoraLocalization.text('Сейчас в процессе', 'In progress'),
        subtitle: LunoraLocalization.text(
          'То, к чему можно вернуться',
          'Things to return to',
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (readingBooks.isEmpty)
              _CompactLine(
                icon: Icons.menu_book_outlined,
                assetPath: LunoraThemeAssets.icon(
                  SettingsService.instance.settings.colorTheme,
                  'books',
                ),
                title: LunoraLocalization.text('Нет книги в процессе чтения'),
                subtitle: LunoraLocalization.text(
                  'Книжный мир ждёт продолжения',
                  'Your bookshelf is waiting for the next chapter',
                ),
                onTap: () => onNavigate(10),
              )
            else
              ...readingBooks.take(2).map(
                (book) => _CompactLine(
                  icon: Icons.menu_book_outlined,
                  assetPath: LunoraThemeAssets.icon(
                    SettingsService.instance.settings.colorTheme,
                    'books',
                  ),
                  title: book.title,
                  subtitle: book.pageCount == null
                      ? LunoraLocalization.text('Читаю сейчас', 'Currently reading')
                      : '${book.currentPage} из ${book.pageCount} страниц',
                  onTap: () => onNavigate(10),
                ),
              ),
            const LunoraThemeDivider(height: 28, opacity: 0.8),
            if (latestDiary.isEmpty)
              _CompactLine(
                icon: Icons.edit_note_outlined,
                assetPath: LunoraThemeAssets.icon(
                  SettingsService.instance.settings.colorTheme,
                  'diary',
                ),
                title: LunoraLocalization.text('Дневник пока пуст'),
                subtitle: LunoraLocalization.text(
                  'Сохрани маленький момент дня',
                ),
                onTap: null,
              )
            else
              ...latestDiary.take(2).map(
                (entry) => _CompactLine(
                  icon: Icons.edit_note_outlined,
                  assetPath: LunoraThemeAssets.icon(
                    SettingsService.instance.settings.colorTheme,
                    'diary',
                  ),
                  title: entry.title.isEmpty
                      ? LunoraLocalization.text('Запись без названия')
                      : entry.title,
                  subtitle: _shortDate(entry.entryDate),
                  onTap: () => onOpenDiaryEntry(entry),
                ),
              ),
          ],
        ),
      );
    }

    return _Panel(
      title: LunoraLocalization.text('Небольшие напоминания', 'Small reminders'),
      subtitle: LunoraLocalization.text(
        'Сводка по другим делам',
        'A summary of other things',
      ),
      child: Column(
        children: [
          _CompactLine(
            icon: Icons.shopping_basket_outlined,
            assetPath: LunoraThemeAssets.icon(
              SettingsService.instance.settings.colorTheme,
              'shopping',
            ),
            title: LunoraLocalization.text('Покупки'),
            subtitle: shoppingItems.isEmpty
                ? LunoraLocalization.text('Список пуст')
                : LunoraLocalization.text('${shoppingItems.length} пунктов ожидают покупки'),
            onTap: onOpenShopping,
          ),
          const LunoraThemeDivider(height: 28, opacity: 0.8),
          _CompactLine(
            icon: Icons.account_balance_wallet_outlined,
            title: LunoraLocalization.text('Активные кредиты'),
            subtitle: activeDebts.isEmpty
                ? LunoraLocalization.text('Нет активных задолженностей')
                : LunoraLocalization.text('${activeDebts.length} активных обязательств'),
            onTap: onOpenDebts,
          ),
        ],
      ),
    );
  }

  String _shortDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year}';
  }
}

// ============================================================
// COMPACT LINE
// ============================================================

class _CompactLine extends StatelessWidget {
  const _CompactLine({
    required this.icon,
    this.assetPath,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final String? assetPath;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: assetPath == null
                    ? Icon(icon, size: 18, color: p.accent)
                    : Padding(
                        padding: const EdgeInsets.all(8),
                        child: LunoraAssetIcon(assetPath!, size: 20),
                      ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.secondary, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: p.secondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardSummaryItem {
  const _DashboardSummaryItem({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
}

class _DashboardSummaryPanel extends StatelessWidget {
  const _DashboardSummaryPanel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.items,
    required this.emptyText,
    required this.onOpen,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<_DashboardSummaryItem> items;
  final String emptyText;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: title,
      subtitle: subtitle,
      child: Column(
        children: [
          if (items.isEmpty)
            _EmptyHint(icon: icon, text: emptyText)
          else
            ...items.map((item) => _CompactLine(
              icon: icon,
              title: item.title,
              subtitle: item.subtitle,
              onTap: onOpen,
            )),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onOpen,
              child: Text(LunoraLocalization.text('Открыть раздел', 'Open section')),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// QUICK ACTIONS
// ============================================================

class _QuickActions extends StatefulWidget {
  const _QuickActions({
    required this.onCreatePlannerNote,
    required this.onCreateDiaryEntry,
    required this.onCreateShoppingItem,
    required this.onCreateRecipe,
    required this.onNavigate,
  });
  final VoidCallback onCreatePlannerNote;
  final VoidCallback onCreateDiaryEntry;
  final VoidCallback onCreateShoppingItem;
  final VoidCallback onCreateRecipe;
  final ValueChanged<int> onNavigate;
  @override
  State<_QuickActions> createState() => _QuickActionsState();
}

class _QuickActionsState extends State<_QuickActions> {
  bool _showAll = false;
  static const _ids = ['planner', 'diary', 'shopping', 'recipe', 'calendar', 'books', 'movies', 'wishlist', 'habits', 'collections', 'finances', 'knowledgeBase', 'studyPlanner'];

  String _title(String id, bool en) => switch (id) {
    'planner' => en ? 'Planner note' : 'Запись в планер',
    'diary' => en ? 'Diary entry' : 'Запись в дневник',
    'shopping' => en ? 'Shopping item' : 'Покупка',
    'recipe' => en ? 'New recipe' : 'Новый рецепт',
    'calendar' => en ? 'Tasks' : 'Задачи',
    'books' => en ? 'Books' : 'Книги',
    'movies' => en ? 'Movies & series' : 'Фильмы и сериалы',
    'wishlist' => en ? 'Wishlist' : 'Желания',
    'habits' => en ? 'Habits' : 'Привычки',
    'collections' => en ? 'Collections' : 'Коллекции',
    'finances' => en ? 'Finances' : 'Финансы',
    'knowledgeBase' => en ? 'Knowledge base' : 'База знаний',
    'studyPlanner' => en ? 'Study planner' : 'Учебный планер',
    _ => id,
  };

  IconData _icon(String id) => switch (id) {
    'planner' => Icons.calendar_view_day_outlined,
    'diary' => Icons.edit_note_outlined,
    'shopping' => Icons.add_shopping_cart_outlined,
    'recipe' => Icons.restaurant_menu_outlined,
    'calendar' => Icons.checklist_rounded,
    'books' => Icons.menu_book_outlined,
    'movies' => Icons.movie_outlined,
    'wishlist' => Icons.favorite_border_rounded,
    'habits' => Icons.spa_outlined,
    'collections' => Icons.collections_bookmark_outlined,
    'finances' => Icons.account_balance_wallet_outlined,
    'knowledgeBase' => Icons.auto_stories_outlined,
    'studyPlanner' => Icons.school_outlined,
    _ => Icons.bolt_rounded,
  };

  String? _asset(String id) {
    const assets = {'planner': 'planner', 'diary': 'diary', 'shopping': 'shopping', 'recipe': 'recipes', 'books': 'books'};
    final key = assets[id];
    return key == null ? null : LunoraThemeAssets.icon(SettingsService.instance.settings.colorTheme, key);
  }

  void _run(String id) {
    switch (id) {
      case 'planner': widget.onCreatePlannerNote(); break;
      case 'diary': widget.onCreateDiaryEntry(); break;
      case 'shopping': widget.onCreateShoppingItem(); break;
      case 'recipe': widget.onCreateRecipe(); break;
      case 'calendar': widget.onNavigate(1); break;
      case 'books': widget.onNavigate(10); break;
      case 'movies': widget.onNavigate(11); break;
      case 'wishlist': widget.onNavigate(13); break;
      case 'habits': widget.onNavigate(14); break;
      case 'collections': widget.onNavigate(15); break;
      case 'finances': widget.onNavigate(6); break;
      case 'knowledgeBase': widget.onNavigate(7); break;
      case 'studyPlanner': widget.onNavigate(5); break;
    }
  }

  Future<void> _configure() async {
    final settings = SettingsService.instance.settings;
    final order = settings.quickActionOrder.where(_ids.contains).toList();
    for (final id in _ids) { if (!order.contains(id)) order.add(id); }
    final visibility = <String, bool>{for (final id in _ids) id: settings.quickActionVisibility[id] ?? true};
    var visibleCount = [4, 6, 8, 13].contains(settings.quickActionVisibleCount) ? settings.quickActionVisibleCount : 4;
    final en = LunoraLocalization.isEnglish;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(en ? 'Customize quick actions' : 'Настроить быстрые действия'),
          content: SizedBox(
            width: 440,
            height: 500,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(en ? 'Choose actions, set their order and how many shortcuts appear before “More”.' : 'Выбери действия, расставь их по порядку и укажи, сколько показывать сразу.', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: Text(en ? 'Visible shortcuts' : 'Кнопок до «Ещё»')),
                  DropdownButton<int>(
                    value: visibleCount,
                    items: [4, 6, 8, 13].map((n) => DropdownMenuItem(value: n, child: Text(n == 13 ? (en ? 'All' : 'Все') : '$n'))).toList(),
                    onChanged: (value) { if (value != null) setDialogState(() => visibleCount = value); },
                  ),
                ]),
                const SizedBox(height: 8),
                Expanded(child: ReorderableListView.builder(
                  itemCount: order.length,
                  onReorder: (oldIndex, newIndex) {
                    setDialogState(() {
                      if (newIndex > oldIndex) newIndex--;
                      final item = order.removeAt(oldIndex);
                      order.insert(newIndex, item);
                    });
                  },
                  itemBuilder: (context, index) {
                    final id = order[index];
                    return ListTile(
                      key: ValueKey(id),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Checkbox(value: visibility[id] ?? true, onChanged: (value) => setDialogState(() => visibility[id] = value ?? true)),
                      title: Text(_title(id, en)),
                      trailing: ReorderableDragStartListener(index: index, child: const Padding(padding: EdgeInsets.all(8), child: Icon(Icons.drag_handle_rounded))),
                    );
                  },
                )),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(en ? 'Cancel' : 'Отмена')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(en ? 'Save' : 'Сохранить')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    try {
      await SettingsService.instance.update(SettingsService.instance.settings.copyWith(
        quickActionOrder: List<String>.from(order),
        quickActionVisibility: Map<String, bool>.from(visibility),
        quickActionVisibleCount: visibleCount,
      ));
      if (mounted) setState(() => _showAll = false);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(en ? 'Could not save quick actions: $error' : 'Не удалось сохранить быстрые действия: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;
    final settings = SettingsService.instance.settings;
    final en = LunoraLocalization.isEnglish;
    final order = settings.quickActionOrder.where(_ids.contains).toList();
    for (final id in _ids) { if (!order.contains(id)) order.add(id); }
    final enabled = order.where((id) => settings.quickActionVisibility[id] ?? true).toList();
    final count = settings.quickActionVisibleCount.clamp(4, _ids.length).toInt();
    final shown = _showAll ? enabled : enabled.take(count).toList();
    return _Panel(
      title: LunoraLocalization.text('Быстрые действия', 'Quick actions'),
      subtitle: LunoraLocalization.text('Частые команды и переходы в один клик', 'Frequent commands and shortcuts in one click'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: _configure, icon: const Icon(Icons.tune_rounded, size: 16), label: Text(en ? 'Customize' : 'Настроить'))),
          if (shown.isNotEmpty)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: shown.map((id) => _ActionChip(
                icon: _icon(id),
                assetPath: _asset(id),
                label: _title(id, en),
                color: switch (id) {
                  'planner' || 'calendar' => p.sagePanel,
                  'diary' || 'books' => p.lavender,
                  'shopping' || 'wishlist' => p.rose,
                  'recipe' || 'collections' => p.accentSoft,
                  _ => p.background,
                },
                onTap: () => _run(id),
              )).toList(),
            )
          else
            Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(en ? 'No actions selected. Customize this panel to add shortcuts.' : 'Действия не выбраны. Открой настройки карточки, чтобы добавить кнопки.', style: TextStyle(color: p.secondary, fontSize: 12))),
          if (enabled.length > count)
            Align(alignment: Alignment.center, child: TextButton(
              onPressed: () => setState(() => _showAll = !_showAll),
              child: Text(_showAll ? (en ? 'Show less' : 'Свернуть') : (en ? 'More actions' : 'Ещё действия')),
            )),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.icon, this.assetPath, required this.label, required this.color, required this.onTap});
  final IconData icon;
  final String? assetPath;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;
    return ActionChip(
      avatar: assetPath == null ? Icon(icon, size: 17, color: p.text) : LunoraAssetIcon(assetPath!, size: 19),
      label: Text(label),
      onPressed: onTap,
      backgroundColor: color,
      side: BorderSide(color: p.border),
      labelStyle: TextStyle(color: p.text, fontSize: 12, fontWeight: FontWeight.w600),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return LunoraPaperSurface(
      borderRadius: LunoraRadius.lg,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: p.text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: p.secondary, fontSize: 11)),
          const SizedBox(height: 10),
          const LunoraThemeDivider(height: 36, opacity: 0.85),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

// ============================================================
// NOTICES AND EMPTY STATES
// ============================================================

class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 8),
          Text(
            LunoraLocalization.text(text),
            style: TextStyle(
              color: p.text,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: p.accent, size: 21),
          const SizedBox(width: 11),
          Expanded(
            child: Text(
              LunoraLocalization.text(text),
              style: TextStyle(color: p.secondary, fontSize: 12, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// DAILY THOUGHT
// ============================================================

class _DailyThought extends StatelessWidget {
  const _DailyThought({
    required this.color,
    required this.textColor,
    required this.accentColor,
  });

  final Color color;
  final Color textColor;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(LunoraRadius.lg),
      ),
      child: Row(
        children: [
          Icon(Icons.spa_outlined, color: accentColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              LunoraLocalization.text('Не обязательно успеть всё. Пусть сегодня найдётся место и для себя.', 'You do not have to do everything. Leave a little room for yourself today.'),
              style: TextStyle(color: textColor, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// ERROR PANEL
// ============================================================

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).extension<LunoraPalette>()!;

    return _Panel(
      title: LunoraLocalization.text('Не удалось загрузить сводку'),
      subtitle: LunoraLocalization.text(LunoraLocalization.text('Данные разделов пока недоступны', 'Section data is currently unavailable')),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: TextStyle(color: p.secondary, fontSize: 11)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(LunoraLocalization.text('Повторить')),
          ),
        ],
      ),
    );
  }
}

class _MobileDashboardStat extends StatelessWidget {
  const _MobileDashboardStat({required this.title, required this.value, required this.icon, required this.tint});
  final String title;
  final int value;
  final IconData icon;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, color: palette.text, size: 19),
            ),
            const Spacer(),
            Text('$value', style: TextStyle(color: palette.text, fontSize: 24, fontWeight: FontWeight.w700)),
          ]),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.secondary, fontSize: 12)),
        ],
      ),
    );
  }
}

class _MobileDashboardAction extends StatelessWidget {
  const _MobileDashboardAction({required this.label, required this.icon, required this.onTap});
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).extension<LunoraPalette>()!;
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minWidth: 142, minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 19, color: palette.accent),
            const SizedBox(width: 8),
            Flexible(child: Text(label, style: TextStyle(color: palette.text, fontSize: 12, fontWeight: FontWeight.w600))),
          ]),
        ),
      ),
    );
  }
}

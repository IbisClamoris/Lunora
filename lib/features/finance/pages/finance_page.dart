import 'package:lunora/core/settings/settings_service.dart';
import 'package:lunora/core/theme/lunora_theme_assets.dart';
import 'package:lunora/core/localization/lunora_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:lunora/shared/widgets/lunora_section_header.dart';
import 'package:lunora/shared/widgets/lunora_section_action.dart';

import 'package:lunora/features/finance/models/finance_models.dart';
import 'package:lunora/features/finance/repositories/finance_repository.dart';
import 'package:lunora/features/finance/services/finance_excel_import_service.dart';

import 'finance_analytics_overview.dart';
import 'finance_budgets_page.dart';
import 'finance_excel_import_page.dart';

enum _TransactionSort { dateNewest, dateOldest, amountHighest, amountLowest }

class FinancePage extends StatefulWidget {
  final int initialTabIndex;

  const FinancePage({super.key, this.initialTabIndex = 0});

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage>
    with SingleTickerProviderStateMixin {
  final FinanceRepository _repository = FinanceRepository.instance;
  final TextEditingController _searchController = TextEditingController();

  late final TabController _tabs;

  bool _loading = true;
  String? _error;

  List<FinanceAccount> _accounts = [];
  List<FinanceCategory> _categories = [];
  List<FinanceTransaction> _transactions = [];
  List<FinanceDebt> _debts = [];

  FinanceTransactionType? _typeFilter;
  String? _accountFilter;
  String? _categoryFilter;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  _TransactionSort _sort = _TransactionSort.dateNewest;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 6,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 5).toInt(),
    );
    _loadData();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final results = await Future.wait([
        _repository.getAccounts(),
        _repository.getCategories(),
        _repository.getTransactions(),
        _repository.getDebts(),
      ]);

      if (!mounted) return;

      setState(() {
        _accounts = results[0] as List<FinanceAccount>;
        _categories = results[1] as List<FinanceCategory>;
        _transactions = results[2] as List<FinanceTransaction>;
        _debts = results[3] as List<FinanceDebt>;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _importExcel() async {
    try {
      final result = await Navigator.of(context).push<FinanceExcelImportResult>(
        MaterialPageRoute(builder: (_) => const FinanceExcelImportPage()),
      );

      if (!mounted || result == null) return;

      await _loadData();

      if (!mounted) return;

      await _showMessage(
        LunoraLocalization.text('Ğ˜Ğ¼Ğ¿Ğ¾Ñ€Ñ‚ Ğ·Ğ°Ğ²ĞµÑ€ÑˆÑ‘Ğ½.\n', 'Import complete.\n') +
        LunoraLocalization.text('Ğ¡Ñ‡ĞµÑ‚Ğ°: ${result.accounts}\n', 'Accounts: ${result.accounts}\n') +
        LunoraLocalization.text('ĞšĞ°Ñ‚ĞµĞ³Ğ¾Ñ€Ğ¸Ğ¸: ${result.categories}\n', 'Categories: ${result.categories}\n') +
        LunoraLocalization.text('ĞĞ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¸: ${result.transactions}\n', 'Transactions: ${result.transactions}\n') +
        LunoraLocalization.text('ĞšÑ€ĞµĞ´Ğ¸Ñ‚Ñ‹: ${result.debts}\n', 'Loans: ${result.debts}\n') +
        LunoraLocalization.text('Ğ‘ÑĞ´Ğ¶ĞµÑ‚Ñ‹: ${result.budgets}\n', 'Budgets: ${result.budgets}\n') +
        LunoraLocalization.text('ĞĞ°ĞºĞ¾Ğ¿Ğ»ĞµĞ½Ğ¸Ñ: ${result.savingsGoals}\n', 'Savings goals: ${result.savingsGoals}\n') +
                LunoraLocalization.text('ĞŸÑ€Ğ¾Ğ¿ÑƒÑ‰ĞµĞ½Ğ¾ Ğ´ÑƒĞ±Ğ»Ğ¸ĞºĞ°Ñ‚Ğ¾Ğ² Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¹: ${result.skippedTransactions}', 'Duplicate transactions skipped: ${result.skippedTransactions}'),
      );
    } catch (error) {
      await _showError(error);
    }
  }

  String _money(int minor, [String? currency]) {
    final selectedCurrency = currency ?? SettingsService.instance.settings.currency;
    final amount = (minor.abs() / 100).toStringAsFixed(2);
    final parts = amount.split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ' ',
    );

    final sign = minor < 0 ? 'âˆ’' : '';
    final symbol = switch (selectedCurrency) {
      'RUB' => 'â‚½',
      'USD' => r'$',
      'EUR' => 'â‚¬',
      _ => currency,
    };

    return '$sign$whole,${parts[1]} $symbol';
  }

  String _date(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.'
        '${date.year}';
  }

  FinanceAccount? _account(String? id) {
    for (final account in _accounts) {
      if (account.id == id) return account;
    }
    return null;
  }

  FinanceCategory? _category(String? id) {
    for (final category in _categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  int _parseMinor(String value) {
    final normalized = value.trim().replaceAll(' ', '').replaceAll(',', '.');
    final amount = double.tryParse(normalized);

    if (amount == null) {
      throw FormatException(LunoraLocalization.text('ĞŸÑ€Ğ¾Ğ²ĞµÑ€ÑŒ Ğ²Ğ²ĞµĞ´Ñ‘Ğ½Ğ½ÑƒÑ ÑÑƒĞ¼Ğ¼Ñƒ.', 'Check the amount you entered.'));
    }

    return (amount * 100).round();
  }

  Future<void> _showError(Object error) async {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error.toString()),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showMessage(String message) async {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(LunoraLocalization.text(message)),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 6),
      ),
    );
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    try {
      await action();
      await _loadData();
      await _showMessage(successMessage ?? LunoraLocalization.text('Ğ˜Ğ·Ğ¼ĞµĞ½ĞµĞ½Ğ¸Ñ ÑĞ¾Ñ…Ñ€Ğ°Ğ½ĞµĞ½Ñ‹.', 'Changes saved.'));
    } catch (error) {
      await _showError(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: LunoraSectionHeader(
                title: LunoraLocalization.text('ĞœĞ¾Ğ¸ Ñ„Ğ¸Ğ½Ğ°Ğ½ÑÑ‹'),
                subtitle: LunoraLocalization.text('Ğ¡Ñ‡ĞµÑ‚Ğ°, Ğ¿Ğ»Ğ°Ğ½Ñ‹, Ğ½Ğ°ĞºĞ¾Ğ¿Ğ»ĞµĞ½Ğ¸Ñ Ğ¸ Ñ„Ğ¸Ğ½Ğ°Ğ½ÑĞ¾Ğ²Ñ‹Ğµ Ñ€ĞµÑˆĞµĞ½Ğ¸Ñ.', 'Accounts, budgets, savings, and financial decisions.'),
                icon: Icons.account_balance_wallet_outlined,
                actions: [
                  LunoraSectionAction(
                    tooltip: LunoraLocalization.text('Ğ˜Ğ¼Ğ¿Ğ¾Ñ€Ñ‚ Ğ¸Ğ· Excel'),
                    onPressed: _importExcel,
                    icon: Icons.file_upload_outlined,
                    label: LunoraLocalization.text('Ğ˜Ğ¼Ğ¿Ğ¾Ñ€Ñ‚ Excel'),
                  ),
                  LunoraSectionAction(
                    tooltip: LunoraLocalization.text('ĞĞ±Ğ½Ğ¾Ğ²Ğ¸Ñ‚ÑŒ'),
                    onPressed: _loadData,
                    icon: Icons.refresh_rounded,
                    label: LunoraLocalization.text('ĞĞ±Ğ½Ğ¾Ğ²Ğ¸Ñ‚ÑŒ'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.65),
                  ),
                ),
                child: TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelColor: colors.onPrimaryContainer,
                  unselectedLabelColor: colors.onSurfaceVariant,
                  labelStyle: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  tabs: [
                    Tab(
                      text: LunoraLocalization.text('ĞĞ±Ğ·Ğ¾Ñ€'),
                      icon: Icon(Icons.dashboard_outlined),
                    ),
                    Tab(
                      text: LunoraLocalization.text('Ğ¡Ñ‡ĞµÑ‚Ğ°'),
                      icon: Icon(Icons.wallet_outlined),
                    ),
                    Tab(
                      text: LunoraLocalization.text('ĞĞ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¸'),
                      icon: Icon(Icons.receipt_long_outlined),
                    ),
                    Tab(
                      text: LunoraLocalization.text('ĞšÑ€ĞµĞ´Ğ¸Ñ‚Ñ‹'),
                      icon: Icon(Icons.credit_card_outlined),
                    ),
                    Tab(
                      text: LunoraLocalization.text('ĞšĞ°Ñ‚ĞµĞ³Ğ¾Ñ€Ğ¸Ğ¸'),
                      icon: Icon(Icons.category_outlined),
                    ),
                    Tab(
                      text: LunoraLocalization.text('Ğ‘ÑĞ´Ğ¶ĞµÑ‚Ñ‹'),
                      icon: Icon(Icons.account_balance_outlined),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                  ? _ErrorView(message: _error!, onRetry: _loadData)
                  : TabBarView(
                      controller: _tabs,
                      children: [
                        _buildOverview(),
                        _buildAccounts(),
                        _buildTransactions(),
                        _buildDebts(),
                        _buildCategories(),
                        const FinanceBudgetsPage(),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _page({
    required Widget child,
    Widget? action,
    bool showDivider = true,
  }) {
    return RefreshIndicator(
      onRefresh: _loadData,
      child: Stack(
        children: [
          ..._pageBotanicalDecorations(),
          ListView(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
            children: [
              if (action != null) ...[
                Align(alignment: Alignment.centerRight, child: action),
                const SizedBox(height: 10),
              ],
              if (showDivider) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Center(
                    child: Opacity(
                      opacity: 0.72,
                      child: SizedBox(
                        width: 210,
                        height: 30,
                        child: SvgPicture.asset(
                          LunoraThemeAssets.divider(
                            SettingsService.instance.settings.colorTheme,
                            compact: true,
                          ),
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
              ],
              child,
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _pageBotanicalDecorations() {
    return [
      Positioned(
        top: 48,
        right: 10,
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.105,
            child: SvgPicture.asset(
              LunoraThemeAssets.decoration(
                SettingsService.instance.settings.colorTheme,
              ),
              width: 118,
              height: 174,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
      Positioned(
        bottom: 34,
        left: 24,
        child: IgnorePointer(
          child: Opacity(
            opacity: 0.11,
            child: SvgPicture.asset(
              LunoraThemeAssets.extra(
                SettingsService.instance.settings.colorTheme,
              ),
              width: 92,
              height: 126,
              fit: BoxFit.contain,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _sectionTitle(
    String title, {
    String? subtitle,
    String? dividerAsset,
    double dividerWidth = 220,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 19,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if (dividerAsset != null)
            Padding(
              padding: const EdgeInsets.only(left: 10, top: 5, bottom: 3),
              child: Opacity(
                opacity: 0.82,
                child: SvgPicture.asset(
                  dividerAsset,
                  width: dividerWidth,
                  height: 24,
                  fit: BoxFit.contain,
                  alignment: Alignment.centerLeft,
                ),
              ),
            ),
          if (subtitle != null) ...[
            const SizedBox(height: 1),
            Text(
              subtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.72),
        ),
        boxShadow: [
          BoxShadow(
            color: colors.shadow.withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(padding: const EdgeInsets.all(15), child: child),
    );
  }

  Widget _buildOverview() {
    return const FinanceAnalyticsOverview();
  }

  IconData _accountIcon(FinanceAccountType type) {
    return switch (type) {
      FinanceAccountType.card => Icons.credit_card,
      FinanceAccountType.bankAccount => Icons.account_balance,
      FinanceAccountType.cash => Icons.payments_outlined,
      FinanceAccountType.other => Icons.wallet_outlined,
    };
  }

  String _accountTypeName(FinanceAccountType type) {
    return switch (type) {
      FinanceAccountType.card => LunoraLocalization.text('Ğ‘Ğ°Ğ½ĞºĞ¾Ğ²ÑĞºĞ°Ñ ĞºĞ°Ñ€Ñ‚Ğ°', 'Bank card'),
      FinanceAccountType.bankAccount => LunoraLocalization.text('Ğ‘Ğ°Ğ½ĞºĞ¾Ğ²ÑĞºĞ¸Ğ¹ ÑÑ‡Ñ‘Ñ‚', 'Bank account'),
      FinanceAccountType.cash => LunoraLocalization.text('ĞĞ°Ğ»Ğ¸Ñ‡Ğ½Ñ‹Ğµ', 'Cash'),
      FinanceAccountType.other => LunoraLocalization.text('Ğ”Ñ€ÑƒĞ³Ğ¾Ğµ', 'Other'),
    };
  }

  Widget _accountCardContent(FinanceAccount account) {
    return FutureBuilder<int>(
      future: _repository.getAccountBalance(account.id),
      builder: (context, snapshot) {
        return Row(
          children: [
            CircleAvatar(radius: 24, child: Icon(_accountIcon(account.type))),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    account.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${_accountTypeName(account.type)} Â· ${account.currency}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (!account.isActive)
                    Text(
                      LunoraLocalization.text('ĞĞµĞ°ĞºÑ‚Ğ¸Ğ²ĞµĞ½'),
                      style: TextStyle(color: Colors.orange),
                    ),
                ],
              ),
            ),
            Text(
              snapshot.hasData ? _money(snapshot.data!, account.currency) : 'â€¦',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAccounts() {
    return _page(
      action: FilledButton.icon(
        onPressed: _addAccount,
        icon: const Icon(Icons.add),
        label: Text(LunoraLocalization.text('Ğ”Ğ¾Ğ±Ğ°Ğ²Ğ¸Ñ‚ÑŒ ÑÑ‡Ñ‘Ñ‚')),
      ),
      child: _accounts.isEmpty
          ? _EmptyView(text: LunoraLocalization.text('Ğ¡Ñ‡ĞµÑ‚Ğ¾Ğ² Ğ¿Ğ¾ĞºĞ° Ğ½ĞµÑ‚.', 'No accounts yet.'))
          : LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 2 : 1;
                final gap = 12.0;
                final itemWidth =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: _accounts.map((account) {
                    return SizedBox(
                      width: itemWidth,
                      child: _card(
                        child: Column(
                          children: [
                            _accountCardContent(account),
                            const Divider(height: 20),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 4,
                              children: [
                                TextButton.icon(
                                  onPressed: () => _editAccount(account),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                  ),
                                  label: Text(
                                    LunoraLocalization.text('Ğ˜Ğ·Ğ¼ĞµĞ½Ğ¸Ñ‚ÑŒ'),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: () => _deleteAccount(account),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 17,
                                  ),
                                  label: Text(
                                    LunoraLocalization.text('Ğ£Ğ´Ğ°Ğ»Ğ¸Ñ‚ÑŒ'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
    );
  }

  Future<void> _addAccount() async {
    final name = TextEditingController();
    final balance = TextEditingController(text: '0');
    final notes = TextEditingController();

    var type = FinanceAccountType.card;
    var currency = 'RUB';

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(LunoraLocalization.text('ĞĞ¾Ğ²Ñ‹Ğ¹ ÑÑ‡Ñ‘Ñ‚')),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: LunoraLocalization.text('ĞĞ°Ğ·Ğ²Ğ°Ğ½Ğ¸Ğµ'),
                      hintText: LunoraLocalization.text(
                        LunoraLocalization.text('ĞĞ°Ğ¿Ñ€Ğ¸Ğ¼ĞµÑ€, ĞÑĞ½Ğ¾Ğ²Ğ½Ğ°Ñ ĞºĞ°Ñ€Ñ‚Ğ°', 'For example, Main card'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<FinanceAccountType>(
                    initialValue: type,
                    decoration: InputDecoration(
                      labelText: LunoraLocalization.text('Ğ¢Ğ¸Ğ¿ ÑÑ‡Ñ‘Ñ‚Ğ°'),
                    ),
                    items: FinanceAccountType.values.map((value) {
                      return DropdownMenuItem(
                        value: value,
                        child: Text(_accountTypeName(value)),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => type = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: currency,
                    decoration: InputDecoration(
                      labelText: LunoraLocalization.text('Ğ’Ğ°Ğ»ÑÑ‚Ğ°'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'RUB',
                        child: Text(LunoraLocalization.text('RUB Â· Ğ ÑƒĞ±Ğ»ÑŒ')),
                      ),
                      DropdownMenuItem(
                        value: 'USD',
                        child: Text(LunoraLocalization.text('USD Â· Ğ”Ğ¾Ğ»Ğ»Ğ°Ñ€')),
                      ),
                      DropdownMenuItem(
                        value: 'EUR',
                        child: Text(LunoraLocalization.text('EUR Â· Ğ•Ğ²Ñ€Ğ¾')),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => currency = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: balance,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: InputDecoration(
                      labelText: LunoraLocalization.text('ĞĞ°Ñ‡Ğ°Ğ»ÑŒĞ½Ñ‹Ğ¹ Ğ±Ğ°Ğ»Ğ°Ğ½Ñ'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notes,
                    decoration: InputDecoration(
                      labelText: LunoraLocalization.text('Ğ—Ğ°Ğ¼ĞµÑ‚ĞºĞ¸'),
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(LunoraLocalization.text('ĞÑ‚Ğ¼ĞµĞ½Ğ°')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(LunoraLocalization.text('Ğ¡Ğ¾Ğ·Ğ´Ğ°Ñ‚ÑŒ')),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      await _runAction(() async {
        await _repository.createAccount(
          name: name.text,
          type: type,
          currency: currency,
          openingBalanceMinor: _parseMinor(balance.text),
          notes: notes.text,
        );
      });
    }

    name.dispose();
    balance.dispose();
    notes.dispose();
  }

  Future<void> _editAccount(FinanceAccount account) async {
    final name = TextEditingController(text: account.name);
    final notes = TextEditingController(text: account.notes);
    var active = account.isActive;

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(LunoraLocalization.text('Ğ˜Ğ·Ğ¼ĞµĞ½Ğ¸Ñ‚ÑŒ ÑÑ‡Ñ‘Ñ‚')),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: LunoraLocalization.text('ĞĞ°Ğ·Ğ²Ğ°Ğ½Ğ¸Ğµ'),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notes,
                  decoration: InputDecoration(
                    labelText: LunoraLocalization.text('Ğ—Ğ°Ğ¼ĞµÑ‚ĞºĞ¸'),
                  ),
                  maxLines: 2,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(LunoraLocalization.text('ĞĞºÑ‚Ğ¸Ğ²ĞµĞ½')),
                  value: active,
                  onChanged: (value) {
                    setDialogState(() => active = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(LunoraLocalization.text('ĞÑ‚Ğ¼ĞµĞ½Ğ°')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(LunoraLocalization.text('Ğ¡Ğ¾Ñ…Ñ€Ğ°Ğ½Ğ¸Ñ‚ÑŒ')),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      await _runAction(() async {
        await _repository.updateAccount(
          FinanceAccount(
            id: account.id,
            name: name.text.trim(),
            type: account.type,
            currency: account.currency,
            openingBalanceMinor: account.openingBalanceMinor,
            isActive: active,
            sortOrder: account.sortOrder,
            notes: notes.text.trim(),
            createdAt: account.createdAt,
            updatedAt: DateTime.now(),
          ),
        );
      });
    }

    name.dispose();
    notes.dispose();
  }

  Future<void> _deleteAccount(FinanceAccount account) async {
    final confirmed = await _confirm(
      LunoraLocalization.text('Ğ£Ğ´Ğ°Ğ»Ğ¸Ñ‚ÑŒ ÑÑ‡Ñ‘Ñ‚ Â«${account.name}Â»?', 'Delete account â€œ${account.name}â€?'),
      LunoraLocalization.text('Ğ•ÑĞ»Ğ¸ Ğº ÑÑ‡Ñ‘Ñ‚Ñƒ Ğ¿Ñ€Ğ¸Ğ²ÑĞ·Ğ°Ğ½Ñ‹ Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¸, Ğ±Ğ°Ğ·Ğ° Ğ´Ğ°Ğ½Ğ½Ñ‹Ñ… Ğ½Ğµ Ğ¿Ğ¾Ğ·Ğ²Ğ¾Ğ»Ğ¸Ñ‚ ĞµĞ³Ğ¾ ÑƒĞ´Ğ°Ğ»Ğ¸Ñ‚ÑŒ.', 'If transactions are linked to this account, the database will prevent its deletion.'),
    );

    if (!confirmed) return;

    await _runAction(
      () => _repository.deleteAccount(account.id),
      successMessage: LunoraLocalization.text('Ğ¡Ñ‡Ñ‘Ñ‚ ÑƒĞ´Ğ°Ğ»Ñ‘Ğ½.', 'Account deleted.'),
    );
  }

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(title),
            content: Text(LunoraLocalization.text(message)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(LunoraLocalization.text('ĞÑ‚Ğ¼ĞµĞ½Ğ°')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(LunoraLocalization.text('Ğ£Ğ´Ğ°Ğ»Ğ¸Ñ‚ÑŒ')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Widget _buildTransactions() {
    final query = _searchController.text.trim().toLowerCase();

    final from = _dateFrom == null
        ? null
        : DateTime(_dateFrom!.year, _dateFrom!.month, _dateFrom!.day);

    final to = _dateTo == null
        ? null
        : DateTime(
            _dateTo!.year,
            _dateTo!.month,
            _dateTo!.day,
            23,
            59,
            59,
            999,
          );

    final filtered = _transactions.where((transaction) {
      if (query.isNotEmpty &&
          !transaction.title.toLowerCase().contains(query) &&
          !transaction.description.toLowerCase().contains(query)) {
        return false;
      }

      if (_typeFilter != null && transaction.type != _typeFilter) {
        return false;
      }

      if (_accountFilter != null &&
          transaction.accountId != _accountFilter &&
          transaction.destinationAccountId != _accountFilter) {
        return false;
      }

      if (_categoryFilter != null &&
          transaction.categoryId != _categoryFilter) {
        return false;
      }

      if (from != null && transaction.transactionDate.isBefore(from)) {
        return false;
      }

      if (to != null && transaction.transactionDate.isAfter(to)) {
        return false;
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      return switch (_sort) {
        _TransactionSort.dateNewest => b.transactionDate.compareTo(
          a.transactionDate,
        ),
        _TransactionSort.dateOldest => a.transactionDate.compareTo(
          b.transactionDate,
        ),
        _TransactionSort.amountHighest => b.amountMinor.compareTo(
          a.amountMinor,
        ),
        _TransactionSort.amountLowest => a.amountMinor.compareTo(b.amountMinor),
      };
    });

    return _page(
      showDivider: false,
      action: FilledButton.icon(
        onPressed: _addTransaction,
        icon: const Icon(Icons.add),
        label: Text(LunoraLocalization.text('ĞĞ¾Ğ²Ğ°Ñ Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ñ')),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(LunoraLocalization.text('ĞŸĞ¾Ğ¸ÑĞº Ğ¸ Ñ„Ğ¸Ğ»ÑŒÑ‚Ñ€Ñ‹')),
          _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  decoration:
                      InputDecoration(
                        labelText: LunoraLocalization.text('ĞŸĞ¾Ğ¸ÑĞº Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¹'),
                        hintText: LunoraLocalization.text(
                          LunoraLocalization.text('ĞĞ°Ğ·Ğ²Ğ°Ğ½Ğ¸Ğµ Ğ¸Ğ»Ğ¸ Ğ¾Ğ¿Ğ¸ÑĞ°Ğ½Ğ¸Ğµ', 'Name or description'),
                        ),
                        prefixIcon: Icon(Icons.search),
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                      ).copyWith(
                        suffixIcon: IconButton(
                          tooltip: LunoraLocalization.text('ĞÑ‡Ğ¸ÑÑ‚Ğ¸Ñ‚ÑŒ Ğ¿Ğ¾Ğ¸ÑĞº'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(_searchController.clear),
                          icon: const Icon(Icons.close, size: 19),
                        ),
                      ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 620 ? 2 : 1;
                    final gap = 10.0;
                    final fieldWidth =
                        (constraints.maxWidth - gap * (columns - 1)) / columns;

                    Widget filterField(Widget child) =>
                        SizedBox(width: fieldWidth, child: child);

                    return Wrap(
                      spacing: gap,
                      runSpacing: 8,
                      children: [
                        filterField(
                          DropdownButtonFormField<FinanceTransactionType?>(
                            initialValue: _typeFilter,
                            isDense: true,
                            decoration: InputDecoration(
                              labelText: LunoraLocalization.text(
                                LunoraLocalization.text('Ğ¢Ğ¸Ğ¿ Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¸', 'Transaction type'),
                              ),
                              isDense: true,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text(
                                  LunoraLocalization.text('Ğ’ÑĞµ Ñ‚Ğ¸Ğ¿Ñ‹'),
                                ),
                              ),
                              DropdownMenuItem(
                                value: FinanceTransactionType.income,
                                child: Text(LunoraLocalization.text('Ğ”Ğ¾Ñ…Ğ¾Ğ´Ñ‹')),
                              ),
                              DropdownMenuItem(
                                value: FinanceTransactionType.expense,
                                child: Text(LunoraLocalization.text('Ğ Ğ°ÑÑ…Ğ¾Ğ´Ñ‹')),
                              ),
                              DropdownMenuItem(
                                value: FinanceTransactionType.transfer,
                                child: Text(
                                  LunoraLocalization.text('ĞŸĞµÑ€ĞµĞ²Ğ¾Ğ´Ñ‹'),
                                ),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _typeFilter = value),
                          ),
                        ),
                        filterField(
                          DropdownButtonFormField<String?>(
                            initialValue: _accountFilter,
                            isDense: true,
                            decoration: InputDecoration(
                              labelText: LunoraLocalization.text('Ğ¡Ñ‡Ñ‘Ñ‚'),
                              isDense: true,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text(
                                  LunoraLocalization.text('Ğ’ÑĞµ ÑÑ‡ĞµÑ‚Ğ°'),
                                ),
                              ),
                              ..._accounts.map(
                                (account) => DropdownMenuItem(
                                  value: account.id,
                                  child: Text(account.name),
                                ),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _accountFilter = value),
                          ),
                        ),
                        filterField(
                          DropdownButtonFormField<String?>(
                            initialValue: _categoryFilter,
                            isDense: true,
                            decoration: InputDecoration(
                              labelText: LunoraLocalization.text('ĞšĞ°Ñ‚ĞµĞ³Ğ¾Ñ€Ğ¸Ñ'),
                              isDense: true,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: null,
                                child: Text(
                                  LunoraLocalization.text('Ğ’ÑĞµ ĞºĞ°Ñ‚ĞµĞ³Ğ¾Ñ€Ğ¸Ğ¸'),
                                ),
                              ),
                              ..._categories.map(
                                (category) => DropdownMenuItem(
                                  value: category.id,
                                  child: Text(category.name),
                                ),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _categoryFilter = value),
                          ),
                        ),
                        filterField(
                          DropdownButtonFormField<_TransactionSort>(
                            initialValue: _sort,
                            isDense: true,
                            decoration: InputDecoration(
                              labelText: LunoraLocalization.text('Ğ¡Ğ¾Ñ€Ñ‚Ğ¸Ñ€Ğ¾Ğ²ĞºĞ°'),
                              isDense: true,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: _TransactionSort.dateNewest,
                                child: Text(
                                  LunoraLocalization.text('Ğ¡Ğ½Ğ°Ñ‡Ğ°Ğ»Ğ° Ğ½Ğ¾Ğ²Ñ‹Ğµ'),
                                ),
                              ),
                              DropdownMenuItem(
                                value: _TransactionSort.dateOldest,
                                child: Text(
                                  LunoraLocalization.text('Ğ¡Ğ½Ğ°Ñ‡Ğ°Ğ»Ğ° ÑÑ‚Ğ°Ñ€Ñ‹Ğµ'),
                                ),
                              ),
                              DropdownMenuItem(
                                value: _TransactionSort.amountHighest,
                                child: Text(
                                  LunoraLocalization.text(
                                    LunoraLocalization.text('Ğ¡Ğ½Ğ°Ñ‡Ğ°Ğ»Ğ° ĞºÑ€ÑƒĞ¿Ğ½Ñ‹Ğµ ÑÑƒĞ¼Ğ¼Ñ‹', 'Largest amounts first'),
                                  ),
                                ),
                              ),
                              DropdownMenuItem(
                                value: _TransactionSort.amountLowest,
                                child: Text(
                                  LunoraLocalization.text(
                                    LunoraLocalization.text('Ğ¡Ğ½Ğ°Ñ‡Ğ°Ğ»Ğ° Ğ¼Ğ°Ğ»ĞµĞ½ÑŒĞºĞ¸Ğµ ÑÑƒĞ¼Ğ¼Ñ‹', 'Smallest amounts first'),
                                  ),
                                ),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) setState(() => _sort = value);
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 7),
                  child: Divider(height: 1),
                ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final half = (constraints.maxWidth - 10) / 2;
                    return Wrap(
                      spacing: 10,
                      children: [
                        SizedBox(
                          width: half,
                          child: _datePickerTile(
                            title: LunoraLocalization.text('Ğ”Ğ°Ñ‚Ğ° Ñ'),
                            date: _dateFrom,
                            onChanged: (value) =>
                                setState(() => _dateFrom = value),
                          ),
                        ),
                        SizedBox(
                          width: half,
                          child: _datePickerTile(
                            title: LunoraLocalization.text('Ğ”Ğ°Ñ‚Ğ° Ğ¿Ğ¾'),
                            date: _dateTo,
                            onChanged: (value) =>
                                setState(() => _dateTo = value),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _resetTransactionFilters,
                    icon: const Icon(Icons.filter_alt_off, size: 17),
                    label: Text(LunoraLocalization.text('Ğ¡Ğ±Ñ€Ğ¾ÑĞ¸Ñ‚ÑŒ Ñ„Ğ¸Ğ»ÑŒÑ‚Ñ€Ñ‹')),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _sectionTitle(
            LunoraLocalization.text('ĞĞ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¸', 'Transactions'),
            subtitle: LunoraLocalization.text('ĞĞ°Ğ¹Ğ´ĞµĞ½Ğ¾: ${filtered.length}'),
          ),
          if (filtered.isEmpty)
            _EmptyView(text: LunoraLocalization.text('ĞĞ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¹ Ğ¿Ğ¾ Ğ²Ñ‹Ğ±Ñ€Ğ°Ğ½Ğ½Ñ‹Ğ¼ ÑƒÑĞ»Ğ¾Ğ²Ğ¸ÑĞ¼ Ğ½Ğµ Ğ½Ğ°Ğ¹Ğ´ĞµĞ½Ğ¾.', 'No transactions match the selected filters.'))
          else
            LayoutBuilder(
              builder: (context, constraints) {
                Widget transactionCard(FinanceTransaction transaction) {
                  final isIncome =
                      transaction.type == FinanceTransactionType.income;
                  final accent = isIncome
                      ? const Color(0xFF668D69)
                      : const Color(0xFFB96F72);
                  return _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              isIncome
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              size: 17,
                              color: accent,
                            ),
                            const SizedBox(width: 7),
                            Expanded(child: _transactionCard(transaction)),
                          ],
                        ),
                        const Divider(height: 14),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Wrap(
                            spacing: 2,
                            children: [
                              if (transaction.debtId == null)
                                IconButton(
                                  tooltip: LunoraLocalization.text('Ğ˜Ğ·Ğ¼ĞµĞ½Ğ¸Ñ‚ÑŒ'),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      _editTransaction(transaction),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 17,
                                  ),
                                ),
                              if (transaction.debtId == null)
                                IconButton(
                                  tooltip: LunoraLocalization.text('Ğ£Ğ´Ğ°Ğ»Ğ¸Ñ‚ÑŒ'),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () =>
                                      _deleteTransaction(transaction),
                                  icon: const Icon(
                                    Icons.delete_outline,
                                    size: 17,
                                  ),
                                ),
                              if (transaction.debtId != null)
                                Chip(
                                  avatar: Icon(Icons.lock_outline, size: 15),
                                  label: Text(
                                    LunoraLocalization.text(
                                      LunoraLocalization.text('ĞŸĞ»Ğ°Ñ‚Ñ‘Ğ¶ Ğ¿Ğ¾ ĞºÑ€ĞµĞ´Ğ¸Ñ‚Ñƒ', 'Loan payment'),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final incomes = filtered
                    .where((item) => item.type == FinanceTransactionType.income)
                    .toList();
                final expenses = filtered
                    .where(
                      (item) => item.type == FinanceTransactionType.expense,
                    )
                    .toList();
                final transfers = filtered
                    .where(
                      (item) => item.type == FinanceTransactionType.transfer,
                    )
                    .toList();
                final columns = constraints.maxWidth >= 900 ? 2 : 1;
                final gap = 12.0;
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;

                Widget transactionColumn(
                  String title,
                  List<FinanceTransaction> items,
                ) {
                  return SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _sectionTitle('$title Â· ${items.length}'),
                        if (items.isEmpty)
                          _EmptyView(text: LunoraLocalization.text('ĞŸĞ¾ĞºĞ° Ğ½ĞµÑ‚ Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¹.', 'No transactions yet.'))
                        else
                          ...items.map(
                            (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 9),
                              child: transactionCard(item),
                            ),
                          ),
                      ],
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: gap,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      children: [
                        transactionColumn(LunoraLocalization.text('Ğ”Ğ¾Ñ…Ğ¾Ğ´Ñ‹', 'Income'), incomes),
                        transactionColumn(LunoraLocalization.text('Ğ Ğ°ÑÑ…Ğ¾Ğ´Ñ‹', 'Expenses'), expenses),
                      ],
                    ),
                    if (transfers.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _sectionTitle(LunoraLocalization.text('ĞŸĞµÑ€ĞµĞ²Ğ¾Ğ´Ñ‹ Â· ${transfers.length}')),
                      ...transfers.map(
                        (item) => Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: transactionCard(item),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  void _resetTransactionFilters() {
    setState(() {
      _searchController.clear();
      _typeFilter = null;
      _accountFilter = null;
      _categoryFilter = null;
      _dateFrom = null;
      _dateTo = null;
      _sort = _TransactionSort.dateNewest;
    });
  }

  Widget _transactionCard(FinanceTransaction transaction) {
    final account = _account(transaction.accountId);
    final destination = _account(transaction.destinationAccountId);
    final category = _category(transaction.categoryId);

    final isIncome = transaction.type == FinanceTransactionType.income;
    final isTransfer = transaction.type == FinanceTransactionType.transfer;

    final color = isTransfer
        ? Theme.of(context).colorScheme.primary
        : isIncome
        ? Colors.green.shade700
        : Theme.of(context).colorScheme.error;

    final prefix = isTransfer
        ? ''
        : isIncome
        ? '+'
        : 'âˆ’';

    final details = <String>[
      _date(transaction.transactionDate),
      if (isTransfer)
        '${account?.name ?? LunoraLocalization.text('Ğ¡Ñ‡Ñ‘Ñ‚', 'Account')} â†’ ${destination?.name ?? LunoraLocalization.text('ĞŸĞ¾Ğ»ÑƒÑ‡Ğ°Ñ‚ĞµĞ»ÑŒ', 'Recipient')}'
      else
        account?.name ?? LunoraLocalization.text('Ğ¡Ñ‡Ñ‘Ñ‚', 'Account'),
      if (!isTransfer && category != null) category.name,
    ];

    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            isTransfer
                ? Icons.swap_horiz
                : isIncome
                ? Icons.arrow_downward
                : Icons.arrow_upward,
            color: color,
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                transaction.title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                details.join(' Â· '),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$prefix${_money(transaction.amountMinor, account?.currency ?? 'RUB')}',
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Future<void> _addTransaction() async {
    if (_accounts.where((account) => account.isActive).isEmpty) {
      await _showMessage(LunoraLocalization.text('Ğ¡Ğ½Ğ°Ñ‡Ğ°Ğ»Ğ° ÑĞ¾Ğ·Ğ´Ğ°Ğ¹ Ğ°ĞºÑ‚Ğ¸Ğ²Ğ½Ñ‹Ğ¹ ÑÑ‡Ñ‘Ñ‚.', 'Create an active account first.'));
      return;
    }

    final title = TextEditingController();
    final amount = TextEditingController();
    final description = TextEditingController();

    var type = FinanceTransactionType.expense;
    var accountId = _accounts.firstWhere((a) => a.isActive).id;
    String? destinationId;
    String? categoryId;
    var date = DateTime.now();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final availableCategories = _categories.where((category) {
            return category.isActive &&
                category.type ==
                    (type == FinanceTransactionType.income
                        ? FinanceCategoryType.income
                        : FinanceCategoryType.expense);
          }).toList();

          final activeAccounts = _accounts
              .where((account) => account.isActive)
              .toList();

          return AlertDialog(
            title: Text(LunoraLocalization.text('ĞĞ¾Ğ²Ğ°Ñ Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ñ')),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<FinanceTransactionType>(
                      initialValue: type,
                      decoration: InputDecoration(
                        labelText: LunoraLocalization.text('Ğ¢Ğ¸Ğ¿ Ğ¾Ğ¿ĞµÑ€Ğ°Ñ†Ğ¸Ğ¸'),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: FinanceTransactionType.income,
                          child: Text(LunoraLocalization.text('Ğ”Ğ¾Ñ…Ğ¾Ğ´')),
                        ),
                        DropdownMenuItem(
                          value: FinanceTransactionType.expense,
                          child: Text(LunoraLocalization.text('Ğ Ğ°ÑÑ…Ğ¾Ğ´')),
                        ),
                        DropdownMenuItem(
                          value: FinanceTransactionType.transfer,
                          child: Text(LunoraLocalization.text(±éíŠw¥ÆÚîÆ­yŞuç~Ê×¬WEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ı]-íİ}½Íİò=ÍÍrÂt–æ—F–ÂÖ÷VçBr’ÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢7W'&VçBÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
-]­=’í--í¢r’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢&FRÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
--­ÂRr’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢–ÖVçBÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	]m]Í]ı}İ½’ı½-br’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢F’ÀĞ¢¶W–&ö&EG—S¢FW‡D–çWEG—RæçVÖ&W"ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	M]İÂı½-]mƒ(	33’r’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢G&÷F÷vä'WGFöäf÷&Ôf–VÆCÄf–ææ6TFV'E7FGW3â€Ğ¢–æ—F–ÅfÇVS¢7FGW2ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
--=r’ÀĞ¢’ÀĞ¢—FV×3¢°Ğ¢G&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢f–ææ6TFV'E7FGW2æ7F—fRÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	­--]Òr’’ÀĞ¢’ÀĞ¢G&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢f–ææ6TFV'E7FGW2çW6VBÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İı=}Rr’’ÀĞ¢’ÀĞ¢G&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢f–ææ6TFV'E7FGW2ç–DöfbÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıí=]Òr’’ÀĞ¢’ÀĞ¢ÒÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢–b‡fÇVRÒçVÆÂ’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ7FGW2ÒfÇVR“°Ğ¢ĞĞ¢ÒÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢öFFU–6¶W%F–ÆR€Ğ¢F—FÆS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
½]M=í’ı½-br’ÀĞ¢FFS¢æW‡E–ÖVçDFFRÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢6WDF–Æöu7FFR‚‚’ÓâæW‡E–ÖVçDFFRÒfÇVR“°Ğ¢ÒÀĞ¢’ÀĞ¢öFFU–6¶W%F–ÆR€Ğ¢F—FÆS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	M-íMíÍ½]İòr’ÀĞ¢FFS¢7F'DFFRÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ7F'DFFRÒfÇVR“°Ğ¢ÒÀĞ¢’ÀĞ¢öFFU–6¶W%F–ÆR€Ğ¢F—FÆS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	M-í­íİ}İòr’ÀĞ¢FFS¢VæDFFRÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢6WDF–Æöu7FFR‚‚’ÓâVæDFFRÒfÇVR“°Ğ¢ÒÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢æ÷FW2ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Í]-­‚r’ÀĞ¢’ÀĞ¢Ö„Æ–æW3¢2ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢7F–öç3¢°Ğ¢FW‡D'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂfÇ6R’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	í-Í]İr’’ÀĞ¢’ÀĞ¢f–ÆÆVD'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂG'VR’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
í]İ-Âr’’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢“°Ğ Ğ¢–b‡&W7VÇBÓÒG'VR’°Ğ¢v—B÷'Vä7F–öâ‚‚’7–æ2°Ğ¢f–æÂ–æ—F–ÄÖ–æ÷"Ò÷'6TÖ–æ÷"†–æ—F–ÂçFW‡B“°Ğ¢f–æÂ7W'&VçDÖ–æ÷"Ò÷'6TÖ–æ÷"†7W'&VçBçFW‡B“°Ğ¢f–æÂ–ÖVçDÖ–æ÷"Ò÷'6TÖ–æ÷"‡–ÖVçBçFW‡B“°Ğ¢f–æÂ&FUfÇVRÒF÷V&ÆRçG'•'6R€Ğ¢&FRçFW‡BçG&–Ò‚’ç&WÆ6TÆÂ‚rÂrÂrâr’ÀĞ¢“°Ğ Ğ¢–b‡&FUfÇVRÓÒçVÆÂÇÂ&FUfÇVRÂ’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=­m‚­í]­-İ=âıím]İ-İ=â--­2ârÂtVçFW"fÆ–B–çFW&W7B&FRâr’“°Ğ¢ĞĞ Ğ¢–b†–æ—F–ÄÖ–æ÷"ÃÒÇÀĞ¢7W'&VçDÖ–æ÷"ÂÇÀĞ¢7W'&VçDÖ–æ÷"â–æ—F–ÄÖ–æ÷"’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıí-]Âı]-íİ}½Íİ=â=ÍÍ2‚-]­=’í--í¢ârÂt6†V6²F†R–æ—F–ÂÖ÷VçBæB7W'&VçB&Ææ6Râr’ÀĞ¢“°Ğ¢ĞĞ Ğ¢–b‡–ÖVçDÖ–æ÷"Â’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	]m]Í]ı}İ½’ı½-bİRÍím]"½-Âí-m-]½Íİ½ÂârÂtÖöçF†Ç’–ÖVçB6ææ÷B&RæVvF—fRâr’ÀĞ¢“°Ğ¢ĞĞ Ğ¢–b‡7FGW2ÓÒf–ææ6TFV'E7FGW2ç–Döfbbb7W'&VçDÖ–æ÷"Ò’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
2ıí=]İİí’}Mí½m]İİí-‚í--í¢Mí½m]Ò½-Â-]Òİ=½âârÂt–BÖöfbFV'B×W7B†fR¦W&ò&Ææ6Râr’ÀĞ¢“°Ğ¢ĞĞ Ğ¢–b†7W'&VçDÖ–æ÷"ÓÒbb7FGW2Òf–ææ6TFV'E7FGW2ç–Döfb’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ı‚İ=½]-íÂí--­R}Mí½m]İİí-ÂMí½mİÍ]-Â--=*½	ıí=]Ü+²ârÂtFV'Bv—F‚¦W&ò&Ææ6R×W7B†fRF†R7FGW2(	Å–Böfn(	Òâr’ÀĞ¢“°Ğ¢ĞĞ Ğ¢v—B÷&W÷6—F÷'’çWFFTFV'B€Ğ¢f–ææ6TFV'B€Ğ¢–C¢FV'Bæ–BÀĞ¢æÖS¢æÖRçFW‡BçG&–Ò‚’ÀĞ¢G—S¢G—RÀĞ¢7&VF—F÷#¢7&VF—F÷"çFW‡BçG&–Ò‚’ÀĞ¢–æ—F–ÄÖ÷VçDÖ–æ÷#¢–æ—F–ÄÖ–æ÷"ÀĞ¢7W'&VçD&Ææ6TÖ–æ÷#¢7W'&VçDÖ–æ÷"ÀĞ¢–çFW&W7E&FS¢&FUfÇVRÀĞ¢ÖöçF†Ç•–ÖVçDÖ–æ÷#¢–ÖVçDÖ–æ÷"ÀĞ¢–ÖVçDF“¢F’çFW‡BçG&–Ò‚’æ—4V×GĞ¢òçVÆÀĞ¢¢–çBç'6R†F’çFW‡BçG&–Ò‚’’ÀĞ¢æW‡E–ÖVçDFFS¢æW‡E–ÖVçDFFRÀĞ¢7F'DFFS¢7F'DFFRÀĞ¢VæDFFS¢VæDFFRÀĞ¢7FGW3¢7FGW2ÀĞ¢æ÷FW3¢æ÷FW2çFW‡BçG&–Ò‚’ÀĞ¢6÷'D÷&FW#¢FV'Bç6÷'D÷&FW"ÀĞ¢7&VFVDC¢FV'Bæ7&VFVDBÀĞ¢WFFVDC¢FFUF–ÖRææ÷r‚’ÀĞ¢’ÀĞ¢“°Ğ¢Ò“°Ğ¢ĞĞ Ğ¢f÷"†f–æÂ6öçG&öÆÆW"–â°Ğ¢æÖRÀĞ¢7&VF—F÷"ÀĞ¢–æ—F–ÂÀĞ¢7W'&VçBÀĞ¢&FRÀĞ¢–ÖVçBÀĞ¢F’ÀĞ¢æ÷FW2ÀĞ¢Ò’°Ğ¢6öçG&öÆÆW"æF—7÷6R‚“°Ğ¢ĞĞ¢ĞĞ Ğ¢gWGW&SÇfö–CâöFDFV'E–ÖVçB„f–ææ6TFV'BFV'B’7–æ2°Ğ¢f–æÂ7F—fT66÷VçG2Òö66÷VçG0Ğ¢çv†W&R‚†66÷VçB’Óâ66÷VçBæ—47F—fRĞ¢çFôÆ—7B‚“°Ğ Ğ¢–b†7F—fT66÷VçG2æ—4V×G’’°Ğ¢v—B÷6†÷tÖW76vR„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
İ}½í}M’­--İ½’}"ârÂt7&VFRâ7F—fR66÷VçBf—'7Bâr’“°Ğ¢&WGW&ã°Ğ¢ĞĞ Ğ¢f–æÂ&–æ6—ÂÒFW‡DVF—F–æt6öçG&öÆÆW"‚“°Ğ¢f–æÂ–çFW&W7BÒFW‡DVF—F–æt6öçG&öÆÆW"‡FW‡C¢sr“°Ğ¢f–æÂæ÷FW2ÒFW‡DVF—F–æt6öçG&öÆÆW"‚“°Ğ Ğ¢f"66÷VçD–BÒ7F—fT66÷VçG2æf—'7Bæ–C°Ğ¢7G&–æsò6FVv÷'”–C°Ğ¢f"–DBÒFFUF–ÖRææ÷r‚“°Ğ Ğ¢f–æÂW‡Vç6T6FVv÷&–W2Òö6FVv÷&–W2çv†W&R‚†6FVv÷'’’°Ğ¢&WGW&â6FVv÷'’æ—47F—fRbb6FVv÷'’çG—RÓÒf–ææ6T6FVv÷'•G—RæW‡Vç6S°Ğ¢Ò’çFôÆ—7B‚“°Ğ Ğ¢f–æÂ&W7VÇBÒv—B6†÷tF–ÆösÆ&ööÃâ€Ğ¢6öçFW‡C¢6öçFW‡BÀĞ¢'V–ÆFW#¢†F–Æöt6öçFW‡B’Óâ7FFVgVÄ'V–ÆFW"€Ğ¢'V–ÆFW#¢†6öçFW‡BÂ6WDF–Æöu7FFR’ÓâÆW'DF–Æör€Ğ¢F—FÆS¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ı½-c¢G¶FV'BææÖWÒr’’ÀĞ¢6öçFVçC¢6—¦VD&÷‚€Ğ¢v–GFƒ¢C#ÀĞ¢6†–ÆC¢6–ævÆT6†–ÆE67&öÆÅf–Wr€Ğ¢6†–ÆC¢6öÇVÖâ€Ğ¢Ö–ä†—56—¦S¢Ö–ä†—56—¦RæÖ–âÀĞ¢6†–ÆG&Vã¢°Ğ¢FW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	í--í¢Mí½=¢GµöÖöæW’†FV'Bæ7W'&VçD&Ææ6TÖ–æ÷"—ÒrÂu&VÖ–æ–ær&Ææ6S¢GµöÖöæW’†FV'Bæ7W'&VçD&Ææ6TÖ–æ÷"—Òr’ÀĞ¢’ÀĞ¢7G–ÆS¢6öç7BFW‡E7G–ÆR†föçEvV–v‡C¢föçEvV–v‡Bçsc’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢G&÷F÷vä'WGFöäf÷&Ôf–VÆCÅ7G&–æsâ€Ğ¢–æ—F–ÅfÇVS¢66÷VçD–BÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
}"ıİòr’ÀĞ¢’ÀĞ¢—FV×3¢7F—fT66÷VçG2æÖ‚†66÷VçB’°Ğ¢&WGW&âG&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢66÷VçBæ–BÀĞ¢6†–ÆC¢FW‡B†66÷VçBææÖR’ÀĞ¢“°Ğ¢Ò’çFôÆ—7B‚’ÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢–b‡fÇVRÒçVÆÂ’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ66÷VçD–BÒfÇVR“°Ğ¢ĞĞ¢ÒÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢&–æ6—ÂÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıí=]İRíİí-İí=âMí½=rÂu&–æ6—Â&W–ÖVçBr’ÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢–çFW&W7BÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıím]İ-²r’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢G&÷F÷vä'WGFöäf÷&Ôf–VÆCÅ7G&–æsóâ€Ğ¢–æ—F–ÅfÇVS¢6FVv÷'”–BÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	­-]=íò]íMí"r’ÀĞ¢’ÀĞ¢—FV×3¢°Ğ¢G&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢çVÆÂÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	]r­-]=í‚r’’ÀĞ¢’ÀĞ¢ââæW‡Vç6T6FVv÷&–W2æÖ€Ğ¢†6FVv÷'’’ÓâG&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢6FVv÷'’æ–BÀĞ¢6†–ÆC¢FW‡B†6FVv÷'’ææÖR’ÀĞ¢’ÀĞ¢’ÀĞ¢ÒÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ6FVv÷'”–BÒfÇVR“°Ğ¢ÒÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢Æ—7EF–ÆR€Ğ¢6öçFVçEFF–æs¢VFvT–ç6WG2ç¦W&òÀĞ¢F—FÆS¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	M-ı½-]mr’’ÀĞ¢7V'F—FÆS¢FW‡B…öFFR‡–DB’’ÀĞ¢G&–Æ–æs¢–6öä'WGFöâ€Ğ¢–6öã¢6öç7B–6öâ„–6öç2æ6ÆVæF%öÖöçF‚’ÀĞ¢öå&W76VC¢‚’7–æ2°Ğ¢f–æÂ6VÆV7FVBÒv—B6†÷tFFU–6¶W"€Ğ¢6öçFW‡C¢6öçFW‡BÀĞ¢–æ—F–ÄFFS¢–DBÀĞ¢f—'7DFFS¢FFUF–ÖRƒ#’ÀĞ¢Æ7DFFS¢FFUF–ÖRƒ#’ÀĞ¢“°Ğ¢–b‡6VÆV7FVBÒçVÆÂ’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ–DBÒ6VÆV7FVB“°Ğ¢ĞĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢æ÷FW2ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Í]-­‚r’ÀĞ¢’ÀĞ¢Ö„Æ–æW3¢"ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢7F–öç3¢°Ğ¢FW‡D'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂfÇ6R’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	í-Í]İr’’ÀĞ¢’ÀĞ¢f–ÆÆVD'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂG'VR’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
í]İ-Âı½-br’’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢“°Ğ Ğ¢–b‡&W7VÇBÓÒG'VR’°Ğ¢v—B÷'Vä7F–öâ‚‚’7–æ2°Ğ¢v—B÷&W÷6—F÷'’æ7&VFTFV'E–ÖVçB€Ğ¢FV'D–C¢FV'Bæ–BÀĞ¢66÷VçD–C¢66÷VçD–BÀĞ¢&–æ6—ÄÖ–æ÷#¢÷'6TÖ–æ÷"‡&–æ6—ÂçFW‡B’ÀĞ¢–çFW&W7DÖ–æ÷#¢÷'6TÖ–æ÷"†–çFW&W7BçFW‡B’ÀĞ¢–DC¢–DBÀĞ¢6FVv÷'”–C¢6FVv÷'”–BÀĞ¢æ÷FW3¢æ÷FW2çFW‡BÀĞ¢“°Ğ¢Ò“°Ğ¢ĞĞ Ğ¢&–æ6—ÂæF—7÷6R‚“°Ğ¢–çFW&W7BæF—7÷6R‚“°Ğ¢æ÷FW2æF—7÷6R‚“°Ğ¢ĞĞ Ğ¢gWGW&SÇfö–CâöVF—DFV'E–ÖVçB€Ğ¢f–ææ6TFV'BFV'BÀĞ¢f–ææ6TFV'E–ÖVçB–ÖVçBÀĞ¢’7–æ2°Ğ¢f–ææ6UG&ç67F–öãòÆ–æ¶VEG&ç67F–öã°Ğ Ğ¢f÷"†f–æÂG&ç67F–öâ–â÷G&ç67F–öç2’°Ğ¢–b‡G&ç67F–öâæ–BÓÒ–ÖVçBçG&ç67F–öä–B’°Ğ¢Æ–æ¶VEG&ç67F–öâÒG&ç67F–öã°Ğ¢'&V³°Ğ¢ĞĞ¢ĞĞ Ğ¢–b†Æ–æ¶VEG&ç67F–öâÓÒçVÆÂ’°Ğ¢v—B÷6†÷tW'&÷"€Ğ¢W†6WF–öâ„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İRİM]İ-ı}İİòíı]mòİ-í=âı½-]mârÂuF†RG&ç67F–öâÆ–æ¶VBFòF†—2–ÖVçBv2æ÷Bf÷VæBâr’’ÀĞ¢“°Ğ¢&WGW&ã°Ğ¢ĞĞ Ğ¢f–æÂF—FÆRÒFW‡DVF—F–æt6öçG&öÆÆW"‡FW‡C¢Æ–æ¶VEG&ç67F–öâçF—FÆR“°Ğ¢f–æÂ&–æ6—ÂÒFW‡DVF—F–æt6öçG&öÆÆW"€Ğ¢FW‡C¢‡–ÖVçBç&–æ6—ÄÖ–æ÷"ò’çFõ7G&–æt4f—†VBƒ"’ÀĞ¢“°Ğ¢f–æÂ–çFW&W7BÒFW‡DVF—F–æt6öçG&öÆÆW"€Ğ¢FW‡C¢‡–ÖVçBæ–çFW&W7DÖ–æ÷"ò’çFõ7G&–æt4f—†VBƒ"’ÀĞ¢“°Ğ¢f–æÂæ÷FW2ÒFW‡DVF—F–æt6öçG&öÆÆW"‡FW‡C¢–ÖVçBææ÷FW2“°Ğ Ğ¢f"66÷VçD–BÒÆ–æ¶VEG&ç67F–öâæ66÷VçD–C°Ğ¢7G&–æsò6FVv÷'”–BÒÆ–æ¶VEG&ç67F–öâæ6FVv÷'”–C°Ğ¢f"–DBÒ–ÖVçBç–DC°Ğ Ğ¢f–æÂf–Æ&ÆT66÷VçG2Òö66÷VçG2çv†W&R‚†66÷VçB’°Ğ¢&WGW&â66÷VçBæ—47F—fRÇÂ66÷VçBæ–BÓÒ66÷VçD–C°Ğ¢Ò’çFôÆ—7B‚“°Ğ Ğ¢f–æÂf–Æ&ÆT6FVv÷&–W2Òö6FVv÷&–W2çv†W&R‚†6FVv÷'’’°Ğ¢&WGW&â6FVv÷'’çG—RÓÒf–ææ6T6FVv÷'•G—RæW‡Vç6Rb`Ğ¢†6FVv÷'’æ—47F—fRÇÂ6FVv÷'’æ–BÓÒ6FVv÷'”–B“°Ğ¢Ò’çFôÆ—7B‚“°Ğ Ğ¢G'’°Ğ¢f–æÂ&W7VÇBÒv—B6†÷tF–ÆösÆ&ööÃâ€Ğ¢6öçFW‡C¢6öçFW‡BÀĞ¢'V–ÆFW#¢†F–Æöt6öçFW‡B’Óâ7FFVgVÄ'V–ÆFW"€Ğ¢'V–ÆFW#¢†6öçFW‡BÂ6WDF–Æöu7FFR’ÓâÆW'DF–Æör€Ğ¢F—FÆS¢FW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Í]İ-Âı½-c¢G¶FV'BææÖWÒr’ÀĞ¢’ÀĞ¢6öçFVçC¢6—¦VD&÷‚€Ğ¢v–GFƒ¢CCÀĞ¢6†–ÆC¢6–ævÆT6†–ÆE67&öÆÅf–Wr€Ğ¢6†–ÆC¢6öÇVÖâ€Ğ¢Ö–ä†—56—¦S¢Ö–ä†—56—¦RæÖ–âÀĞ¢6†–ÆG&Vã¢°Ğ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢F—FÆRÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İ}-İRíı]m‚r’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢G&÷F÷vä'WGFöäf÷&Ôf–VÆCÅ7G&–æsâ€Ğ¢–æ—F–ÅfÇVS¢66÷VçD–BÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
}"ıİòr’ÀĞ¢’ÀĞ¢—FV×3¢f–Æ&ÆT66÷VçG2æÖ‚†66÷VçB’°Ğ¢&WGW&âG&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢66÷VçBæ–BÀĞ¢6†–ÆC¢FW‡B†66÷VçBææÖR’ÀĞ¢“°Ğ¢Ò’çFôÆ—7B‚’ÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢–b‡fÇVRÒçVÆÂ’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ66÷VçD–BÒfÇVR“°Ğ¢ĞĞ¢ÒÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢&–æ6—ÂÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıí=]İRíİí-İí=âMí½=rÂu&–æ6—Â&W–ÖVçBr’ÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢–çFW&W7BÀĞ¢¶W–&ö&EG—S¢6öç7BFW‡D–çWEG—RæçVÖ&W%v—F„÷F–öç2€Ğ¢FV6–ÖÃ¢G'VRÀĞ¢’ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıím]İ-²r’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢G&÷F÷vä'WGFöäf÷&Ôf–VÆCÅ7G&–æsóâ€Ğ¢–æ—F–ÅfÇVS¢6FVv÷'”–BÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	­-]=íò]íMí"rÂtW‡Vç6R6FVv÷'’r’ÀĞ¢’ÀĞ¢’ÀĞ¢—FV×3¢°Ğ¢G&÷F÷väÖVçT—FVÓÅ7G&–æsóâ€Ğ¢fÇVS¢çVÆÂÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	]r­-]=í‚r’’ÀĞ¢’ÀĞ¢ââæf–Æ&ÆT6FVv÷&–W2æÖ€Ğ¢†6FVv÷'’’ÓâG&÷F÷väÖVçT—FVÓÅ7G&–æsóâ€Ğ¢fÇVS¢6FVv÷'’æ–BÀĞ¢6†–ÆC¢FW‡B†6FVv÷'’ææÖR’ÀĞ¢’ÀĞ¢’ÀĞ¢ÒÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ6FVv÷'”–BÒfÇVR“°Ğ¢ÒÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢Æ—7EF–ÆR€Ğ¢6öçFVçEFF–æs¢VFvT–ç6WG2ç¦W&òÀĞ¢F—FÆS¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	M-ı½-]mr’’ÀĞ¢7V'F—FÆS¢FW‡B…öFFR‡–DB’’ÀĞ¢G&–Æ–æs¢–6öä'WGFöâ€Ğ¢FööÇF—¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Í]İ-ÂM-2r’ÀĞ¢–6öã¢6öç7B–6öâ„–6öç2æ6ÆVæF%öÖöçF‚’ÀĞ¢öå&W76VC¢‚’7–æ2°Ğ¢f–æÂ6VÆV7FVBÒv—B6†÷tFFU–6¶W"€Ğ¢6öçFW‡C¢6öçFW‡BÀĞ¢–æ—F–ÄFFS¢–DBÀĞ¢f—'7DFFS¢FFUF–ÖRƒ#’ÀĞ¢Æ7DFFS¢FFUF–ÖRƒ#’ÀĞ¢“°Ğ Ğ¢–b‡6VÆV7FVBÒçVÆÂ’°Ğ¢6WDF–Æöu7FFR‚‚’Óâ–DBÒ6VÆV7FVB“°Ğ¢ĞĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢‚’ÀĞ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢æ÷FW2ÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Í]-­‚r’ÀĞ¢’ÀĞ¢Ö„Æ–æW3¢2ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢7F–öç3¢°Ğ¢FW‡D'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂfÇ6R’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	í-Í]İr’’ÀĞ¢’ÀĞ¢f–ÆÆVD'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂG'VR’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
í]İ-Âr’’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢“°Ğ Ğ¢–b‡&W7VÇBÓÒG'VR’°Ğ¢f"6fVBÒfÇ6S°Ğ Ğ¢v—B÷'Vä7F–öâ‚‚’7–æ2°Ğ¢f–æÂ&–æ6—ÄÖ–æ÷"Ò÷'6TÖ–æ÷"‡&–æ6—ÂçFW‡B“°Ğ¢f–æÂ–çFW&W7DÖ–æ÷"Ò÷'6TÖ–æ÷"†–çFW&W7BçFW‡B“°Ğ Ğ¢–b‡F—FÆRçFW‡BçG&–Ò‚’æ—4V×G’’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=­m‚İ}-İRíı]m‚ârÂtVçFW"G&ç67F–öâæÖRâr’“°Ğ¢ĞĞ Ğ¢–b‡&–æ6—ÄÖ–æ÷"ÂÇÂ–çFW&W7DÖ–æ÷"Â’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=ÍÍ²İRÍí=="½-Âí-m-]½Íİ½Í‚ârÂtÖ÷VçG26ææ÷B&RæVvF—fRâr’“°Ğ¢ĞĞ Ğ¢–b‡&–æ6—ÄÖ–æ÷"²–çFW&W7DÖ–æ÷"ÃÒ’°Ğ¢F‡&÷rf÷&ÖDW†6WF–öâ€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=ÍÍı½-]mMí½mİ½-Âí½ÍRİ=½òârÂu–ÖVçBÖ÷VçB×W7B&Rw&VFW"F†â¦W&òâr’ÀĞ¢“°Ğ¢ĞĞ Ğ¢v—B÷&W÷6—F÷'’çWFFTFV'E–ÖVçB€Ğ¢–ÖVçC¢f–ææ6TFV'E–ÖVçB€Ğ¢–C¢–ÖVçBæ–BÀĞ¢FV'D–C¢–ÖVçBæFV'D–BÀĞ¢G&ç67F–öä–C¢–ÖVçBçG&ç67F–öä–BÀĞ¢Ö÷VçDÖ–æ÷#¢&–æ6—ÄÖ–æ÷"²–çFW&W7DÖ–æ÷"ÀĞ¢&–æ6—ÄÖ–æ÷#¢&–æ6—ÄÖ–æ÷"ÀĞ¢–çFW&W7DÖ–æ÷#¢–çFW&W7DÖ–æ÷"ÀĞ¢–DC¢–DBÀĞ¢æ÷FW3¢æ÷FW2çFW‡BçG&–Ò‚’ÀĞ¢7&VFVDC¢–ÖVçBæ7&VFVDBÀĞ¢’ÀĞ¢66÷VçD–C¢66÷VçD–BÀĞ¢F—FÆS¢F—FÆRçFW‡BçG&–Ò‚’ÀĞ¢6FVv÷'”–C¢6FVv÷'”–BÀĞ¢“°Ğ Ğ¢6fVBÒG'VS°Ğ¢ÒÂ7V66W74ÖW76vS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ı½-bíİí-½ÒârÂu–ÖVçBWFFVBâr’“°Ğ Ğ¢–b‡6fVBbbÖ÷VçFVB’°Ğ¢v—B÷6†÷tFV'D†—7F÷'’†FV'B“°Ğ¢ĞĞ¢ĞĞ¢Òf–æÆÇ’°Ğ¢F—FÆRæF—7÷6R‚“°Ğ¢&–æ6—ÂæF—7÷6R‚“°Ğ¢–çFW&W7BæF—7÷6R‚“°Ğ¢æ÷FW2æF—7÷6R‚“°Ğ¢ĞĞ¢ĞĞ Ğ¢gWGW&SÇfö–Câ÷6†÷tFV'D†—7F÷'’„f–ææ6TFV'BFV'B’7–æ2°Ğ¢G'’°Ğ¢f–æÂ–ÖVçG2Òv—B÷&W÷6—F÷'’ævWDFV'E–ÖVçG2†FV'Bæ–B“°Ğ Ğ¢–b‚Ö÷VçFVB’&WGW&ã°Ğ Ğ¢v—B6†÷tF–ÆösÇfö–Câ€Ğ¢6öçFW‡C¢6öçFW‡BÀĞ¢'V–ÆFW#¢†F–Æöt6öçFW‡B’ÓâÆW'DF–Æör€Ğ¢F—FÆS¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	-íó¢G¶FV'BææÖWÒr’’ÀĞ¢6öçFVçC¢6—¦VD&÷‚€Ğ¢v–GFƒ¢SÀĞ¢6†–ÆC¢–ÖVçG2æ—4V×GĞ¢òôV×G•f–Wr‡FW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ı½-]m]’ıí­İ]"ârÂtæò–ÖVçG2–WBâr’Ğ¢¢Æ—7Ef–Wrç6W&FVB€Ğ¢6‡&–æµw&¢G'VRÀĞ¢—FVÔ6÷VçC¢–ÖVçG2æÆVæwF‚ÀĞ¢6W&F÷$'V–ÆFW#¢…òÂò’Óâ6öç7BF—f–FW"‚’ÀĞ¢—FVÔ'V–ÆFW#¢†6öçFW‡BÂ–æFW‚’°Ğ¢f–æÂ–ÖVçBÒ–ÖVçG5¶–æFW…Ó°Ğ Ğ¢&WGW&âÆ—7EF–ÆR€Ğ¢6öçFVçEFF–æs¢VFvT–ç6WG2ç¦W&òÀĞ¢F—FÆS¢FW‡B€Ğ¢öÖöæW’‡–ÖVçBæÖ÷VçDÖ–æ÷"’ÀĞ¢7G–ÆS¢6öç7BFW‡E7G–ÆR†föçEvV–v‡C¢föçEvV–v‡Bçsc’ÀĞ¢’ÀĞ¢7V'F—FÆS¢FW‡B€Ğ¢rGµöFFR‡–ÖVçBç–DB—ÕÆâr°Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	íİí-İí’Mí½3¢rÂu&–æ6—Ã¢r’°Ğ¢rGµöÖöæW’‡–ÖVçBç&–æ6—ÄÖ–æ÷"—ÕÆâr°Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıím]İ-³¢GµöÖöæW’‡–ÖVçBæ–çFW&W7DÖ–æ÷"—ÒrÂt–çFW&W7C¢GµöÖöæW’‡–ÖVçBæ–çFW&W7DÖ–æ÷"—Òr’°Ğ¢rG·–ÖVçBææ÷FW2çG&–Ò‚’æ—4æ÷DV×G’òuÆâG·–ÖVçBææ÷FW7Òr¢rwÒrÀĞ¢’ÀĞ¢—5F‡&VTÆ–æS¢G'VRÀĞ¢G&–Æ–æs¢w&€Ğ¢76–æs¢ÀĞ¢6†–ÆG&Vã¢°Ğ¢–6öä'WGFöâ€Ğ¢FööÇF—¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Í]İ-Âı½-brÂtVF—B–ÖVçBr’ÀĞ¢’ÀĞ¢–6öã¢6öç7B–6öâ„–6öç2æVF—Eö÷WFÆ–æVB’ÀĞ¢öå&W76VC¢‚’7–æ2°Ğ¢æf–vF÷"ç÷†F–Æöt6öçFW‡B“°Ğ Ğ¢v—BöVF—DFV'E–ÖVçB†FV'BÂ–ÖVçB“°Ğ¢ÒÀĞ¢’ÀĞ¢–6öä'WGFöâ€Ğ¢FööÇF—¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=M½-Âı½-brÂtFVÆWFR–ÖVçBr’ÀĞ¢’ÀĞ¢–6öã¢6öç7B–6öâ„–6öç2æFVÆWFUö÷WFÆ–æR’ÀĞ¢öå&W76VC¢‚’7–æ2°Ğ¢f–æÂ6öæf—&ÖVBÒv—Bö6öæf—&Ò€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=M½-Âı½-còrÂtFVÆWFR–ÖVçCòr’ÀĞ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	í--í¢}Mí½m]İİí-‚=M]"-í-İí-½]ÒârÂuF†R÷WG7FæF–ær&Ææ6Rv–ÆÂ&R&W7F÷&VBâr’ÀĞ¢“°Ğ Ğ¢–b‚6öæf—&ÖVB’&WGW&ã°Ğ Ğ¢v—B÷'Vä7F–öâ€Ğ¢‚’ÓàĞ¢÷&W÷6—F÷'’æFVÆWFTFV'E–ÖVçB‡–ÖVçBæ–B’ÀĞ¢7V66W74ÖW76vS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ı½-b=M½ÒârÂu–ÖVçBFVÆWFVBâr’ÀĞ¢“°Ğ Ğ¢–b†F–Æöt6öçFW‡BæÖ÷VçFVB’°Ğ¢æf–vF÷"ç÷†F–Æöt6öçFW‡B“°Ğ¢ĞĞ¢ÒÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢“°Ğ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢7F–öç3¢°Ğ¢FW‡D'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡B’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}­½-Âr’’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢“°Ğ¢Ò6F6‚†W'&÷"’°Ğ¢v—B÷6†÷tW'&÷"†W'&÷"“°Ğ¢ĞĞ¢ĞĞ Ğ¢gWGW&SÇfö–CâöFVÆWFTFV'B„f–ææ6TFV'BFV'B’7–æ2°Ğ¢f–æÂ6öæf—&ÖVBÒv—Bö6öæf—&Ò€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=M½-Â}Mí½m]İİí-ÃòrÂtFVÆWFRFV'Còr’ÀĞ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=M½-Â*²G¶FV'BææÖWÜ+³ò	}Mí½m]İİí-Â-í]’ı½-]m]’=M½-Âİ]½Í}òârÂtFVÆWFR(	ÂG¶FV'BææÖWŞ(	ÓòFV'Bv—F‚–ÖVçB†—7F÷'’6ææ÷B&RFVÆWFVBâr’ÀĞ¢“°Ğ Ğ¢–b‚6öæf—&ÖVB’&WGW&ã°Ğ Ğ¢v—B÷'Vä7F–öâ€Ğ¢‚’Óâ÷&W÷6—F÷'’æFVÆWFTFV'B†FV'Bæ–B’ÀĞ¢7V66W74ÖW76vS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	}Mí½m]İİí-Â=M½]İârÂtFV'BFVÆWFVBâr’ÀĞ¢“°Ğ¢ĞĞ Ğ¢v–FvWBö'V–ÆD6FVv÷&–W2‚’°Ğ¢v–FvWB6FVv÷'”6öÇVÖâ„f–ææ6T6FVv÷'•G—RG—R’°Ğ¢f–æÂ—4–æ6öÖRÒG—RÓÒf–ææ6T6FVv÷'•G—Ræ–æ6öÖS°Ğ¢&WGW&âW‡æFVB€Ğ¢6†–ÆC¢6öÇVÖâ€Ğ¢7&÷74†—4Æ–væÖVçC¢7&÷74†—4Æ–væÖVçBç7F'BÀĞ¢6†–ÆG&Vã¢°Ğ¢÷6V7F–öåF—FÆR†—4–æ6öÖRòÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	Mí]íM²r’¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
]íM²r’’ÀĞ¢ââåö6FVv÷'”Æ—7B‡G—R’ÀĞ¢ÒÀĞ¢’ÀĞ¢“°Ğ¢ĞĞ Ğ¢&WGW&â÷vR€Ğ¢7F–öã¢f–ÆÆVD'WGFöâæ–6öâ€Ğ¢öå&W76VC¢öFD6FVv÷'’ÀĞ¢–6öã¢6öç7B–6öâ„–6öç2æFB’ÀĞ¢Æ&VÃ¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	Mí--Â­-]=íâr’’ÀĞ¢’ÀĞ¢6†–ÆC¢Æ–÷WD'V–ÆFW"€Ğ¢'V–ÆFW#¢†6öçFW‡BÂ6öç7G&–çG2’°Ğ¢–b†6öç7G&–çG2æÖ…v–GF‚Âsc’°Ğ¢&WGW&â6öÇVÖâ€Ğ¢7&÷74†—4Æ–væÖVçC¢7&÷74†—4Æ–væÖVçBç7F'BÀĞ¢6†–ÆG&Vã¢°Ğ¢÷6V7F–öåF—FÆR„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	Mí]íM²r’’ÀĞ¢ââåö6FVv÷'”Æ—7B„f–ææ6T6FVv÷'•G—Ræ–æ6öÖR’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢B’ÀĞ¢÷6V7F–öåF—FÆR„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
]íM²r’’ÀĞ¢ââåö6FVv÷'”Æ—7B„f–ææ6T6FVv÷'•G—RæW‡Vç6R’ÀĞ¢ÒÀĞ¢“°Ğ¢ĞĞ Ğ¢&WGW&â&÷r€Ğ¢7&÷74†—4Æ–væÖVçC¢7&÷74†—4Æ–væÖVçBç7F'BÀĞ¢6†–ÆG&Vã¢°Ğ¢6FVv÷'”6öÇVÖâ„f–ææ6T6FVv÷'•G—Ræ–æ6öÖR’ÀĞ¢6öç7B6—¦VD&÷‚‡v–GFƒ¢b’ÀĞ¢6FVv÷'”6öÇVÖâ„f–ææ6T6FVv÷'•G—RæW‡Vç6R’ÀĞ¢ÒÀĞ¢“°Ğ¢ÒÀĞ¢’ÀĞ¢“°Ğ¢ĞĞ Ğ¢Æ—7CÅv–FvWCâö6FVv÷'”Æ—7B„f–ææ6T6FVv÷'•G—RG—R’°Ğ¢f–æÂ—FV×2Òö6FVv÷&–W2çv†W&R‚†6FVv÷'’’Óâ6FVv÷'’çG—RÓÒG—R“°Ğ Ğ¢–b†—FV×2æ—4V×G’’°Ğ¢&WGW&âµôV×G•f–Wr‡FW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	­-]=í’ıí­İ]"ârÂtæò6FVv÷&–W2–WBâr’•Ó°Ğ¢ĞĞ Ğ¢&WGW&â—FV×2æÖ‚†6FVv÷'’’°Ğ¢&WGW&âFF–ær€Ğ¢FF–æs¢6öç7BVFvT–ç6WG2æöæÇ’†&÷GFöÓ¢‚’ÀĞ¢6†–ÆC¢ö6&B€Ğ¢6†–ÆC¢&÷r€Ğ¢6†–ÆG&Vã¢°Ğ¢–6öâ€Ğ¢G—RÓÒf–ææ6T6FVv÷'•G—Ræ–æ6öÖPĞ¢ò–6öç2æFEö6—&6ÆUö÷WFÆ–æPĞ¢¢–6öç2ç&VÖ÷fUö6—&6ÆUö÷WFÆ–æRÀĞ¢6—¦S¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚‡v–GFƒ¢’’ÀĞ¢W‡æFVB€Ğ¢6†–ÆC¢FW‡B€Ğ¢6FVv÷'’ææÖRÀĞ¢7G–ÆS¢6öç7BFW‡E7G–ÆR€Ğ¢föçE6—¦S¢2ÀĞ¢föçEvV–v‡C¢föçEvV–v‡BçscÀĞ¢’ÀĞ¢’ÀĞ¢’ÀĞ¢–b‚6FVv÷'’æ—47F—fRĞ¢FW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İ]­--İr’ÀĞ¢7G–ÆS¢FW‡E7G–ÆR†6öÆ÷#¢6öÆ÷'2æ÷&ævRÂföçE6—¦S¢’ÀĞ¢’ÀĞ¢–6öä'WGFöâ€Ğ¢FööÇF—¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=M½-Âr’ÀĞ¢f—7VÄFVç6—G“¢f—7VÄFVç6—G’æ6ö×7BÀĞ¢6öç7G&–çG3¢6öç7B&÷„6öç7G&–çG2†Ö–åv–GFƒ¢3BÂÖ–ä†V–v‡C¢3B’ÀĞ¢öå&W76VC¢‚’ÓâöFVÆWFT6FVv÷'’†6FVv÷'’’ÀĞ¢–6öã¢6öç7B–6öâ„–6öç2æFVÆWFUö÷WFÆ–æRÂ6—¦S¢‚’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢“°Ğ¢Ò’çFôÆ—7B‚“°Ğ¢ĞĞ Ğ¢gWGW&SÇfö–CâöFD6FVv÷'’‚’7–æ2°Ğ¢f–æÂæÖRÒFW‡DVF—F–æt6öçG&öÆÆW"‚“°Ğ¢f"G—RÒf–ææ6T6FVv÷'•G—RæW‡Vç6S°Ğ Ğ¢f–æÂ&W7VÇBÒv—B6†÷tF–ÆösÆ&ööÃâ€Ğ¢6öçFW‡C¢6öçFW‡BÀĞ¢'V–ÆFW#¢†F–Æöt6öçFW‡B’Óâ7FFVgVÄ'V–ÆFW"€Ğ¢'V–ÆFW#¢†6öçFW‡BÂ6WDF–Æöu7FFR’ÓâÆW'DF–Æör€Ğ¢F—FÆS¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İí-ò­-]=íòr’’ÀĞ¢6öçFVçC¢6—¦VD&÷‚€Ğ¢v–GFƒ¢3ƒÀĞ¢6†–ÆC¢6öÇVÖâ€Ğ¢Ö–ä†—56—¦S¢Ö–ä†—56—¦RæÖ–âÀĞ¢6†–ÆG&Vã¢°Ğ¢FW‡Df–VÆB€Ğ¢6öçG&öÆÆW#¢æÖRÀĞ¢WFöfö7W3¢G'VRÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İ}-İRr’ÀĞ¢’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢G&÷F÷vä'WGFöäf÷&Ôf–VÆCÄf–ææ6T6FVv÷'•G—Sâ€Ğ¢–æ—F–ÅfÇVS¢G—RÀĞ¢FV6÷&F–öã¢–çWDFV6÷&F–öâ€Ğ¢Æ&VÅFW‡C¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
-òr’ÀĞ¢’ÀĞ¢—FV×3¢°Ğ¢G&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢f–ææ6T6FVv÷'•G—Ræ–æ6öÖRÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	Mí]íM²r’’ÀĞ¢’ÀĞ¢G&÷F÷väÖVçT—FVÒ€Ğ¢fÇVS¢f–ææ6T6FVv÷'•G—RæW‡Vç6RÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
]íM²r’’ÀĞ¢’ÀĞ¢ÒÀĞ¢öä6†ævVC¢‡fÇVR’°Ğ¢–b‡fÇVRÒçVÆÂ’6WDF–Æöu7FFR‚‚’ÓâG—RÒfÇVR“°Ğ¢ÒÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢7F–öç3¢°Ğ¢FW‡D'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂfÇ6R’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	í-Í]İr’’ÀĞ¢’ÀĞ¢f–ÆÆVD'WGFöâ€Ğ¢öå&W76VC¢‚’Óâæf–vF÷"ç÷†F–Æöt6öçFW‡BÂG'VR’ÀĞ¢6†–ÆC¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
í}M-Âr’’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢“°Ğ Ğ¢–b‡&W7VÇBÓÒG'VR’°Ğ¢v—B÷'Vä7F–öâ‚‚’7–æ2°Ğ¢v—B÷&W÷6—F÷'’æ7&VFT6FVv÷'’†æÖS¢æÖRçFW‡BÂG—S¢G—R“°Ğ¢Ò“°Ğ¢ĞĞ Ğ¢æÖRæF—7÷6R‚“°Ğ¢ĞĞ Ğ¢gWGW&SÇfö–CâöFVÆWFT6FVv÷'’„f–ææ6T6FVv÷'’6FVv÷'’’7–æ2°Ğ¢f–æÂ6öæf—&ÖVBÒv—Bö6öæf—&Ò€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}
=M½-Â­-]=íãòrÂtFVÆWFR6FVv÷'“òr’ÀĞ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	­-]=íò*²G¶6FVv÷'’ææÖWÜ+²=M]"=M½]İâ	íı]m‚í]İı-ò]r­-]=í‚ârÂt6FVv÷'’(	ÂG¶6FVv÷'’ææÖWŞ(	Òv–ÆÂ&RFVÆWFVBâG&ç67F–öç2v–ÆÂ&VÖ–âVæ6FVv÷&—¦VBâr’ÀĞ¢“°Ğ Ğ¢–b‚6öæf—&ÖVB’&WGW&ã°Ğ Ğ¢v—B÷'Vä7F–öâ€Ğ¢‚’Óâ÷&W÷6—F÷'’æFVÆWFT6FVv÷'’†6FVv÷'’æ–B’ÀĞ¢7V66W74ÖW76vS¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	­-]=íò=M½]İârÂt6FVv÷'’FVÆWFVBâr’ÀĞ¢“°Ğ¢ĞĞ§ĞĞ Ğ¦6Æ72ôV×G•f–WrW‡FVæG27FFVÆW75v–FvWB°Ğ¢ôV×G•f–Wr‡·&WV—&VBF†—2çFW‡GÒ“°Ğ Ğ¢f–æÂ7G&–ærFW‡C°Ğ Ğ¢÷fW'&–FPĞ¢v–FvWB'V–ÆB„'V–ÆD6öçFW‡B6öçFW‡B’°Ğ¢&WGW&â6öçF–æW"€Ğ¢v–GFƒ¢F÷V&ÆRæ–æf–æ—G’ÀĞ¢FF–æs¢6öç7BVFvT–ç6WG2æÆÂƒ#B’ÀĞ¢FV6÷&F–öã¢&÷„FV6÷&F–öâ€Ğ¢6öÆ÷#¢F†VÖRæöb†6öçFW‡B’æ6öÆ÷%66†VÖRç7W&f6T6öçF–æW$Æ÷rÀĞ¢&÷&FW%&F—W3¢&÷&FW%&F—W2æ6—&7VÆ"ƒB’ÀĞ¢’ÀĞ¢6†–ÆC¢6öÇVÖâ€Ğ¢6†–ÆG&Vã¢°Ğ¢–6öâ€Ğ¢–6öç2æ–æ&÷…ö÷WFÆ–æVBÀĞ¢6—¦S¢3ÀĞ¢6öÆ÷#¢F†VÖRæöb†6öçFW‡B’æ6öÆ÷%66†VÖRæöå7W&f6Uf&–çBÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢’ÀĞ¢FW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‡FW‡B’ÀĞ¢FW‡DÆ–vã¢FW‡DÆ–vâæ6VçFW"ÀĞ¢7G–ÆS¢F†VÖRæöb†6öçFW‡B’çFW‡EF†VÖRæ&öG”ÖVF—VÒÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢“°Ğ¢ĞĞ§ĞĞ Ğ¦6Æ72ôW'&÷%f–WrW‡FVæG27FFVÆW75v–FvWB°Ğ¢6öç7BôW'&÷%f–Wr‡·&WV—&VBF†—2æÖW76vRÂ&WV—&VBF†—2æöå&WG'—Ò“°Ğ Ğ¢f–æÂ7G&–ærÖW76vS°Ğ¢f–æÂfö–D6ÆÆ&6²öå&WG'“°Ğ Ğ¢÷fW'&–FPĞ¢v–FvWB'V–ÆB„'V–ÆD6öçFW‡B6öçFW‡B’°Ğ¢&WGW&â6VçFW"€Ğ¢6†–ÆC¢FF–ær€Ğ¢FF–æs¢6öç7BVFvT–ç6WG2æÆÂƒ#B’ÀĞ¢6†–ÆC¢6öÇVÖâ€Ğ¢Ö–ä†—56—¦S¢Ö–ä†—56—¦RæÖ–âÀĞ¢6†–ÆG&Vã¢°Ğ¢6öç7B–6öâ„–6öç2æW'&÷%ö÷WFÆ–æRÂ6—¦S¢3‚’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢"’ÀĞ¢FW‡B€Ğ¢ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	İR=M½íÂ}==}-ÂMİİ²r’ÀĞ¢7G–ÆS¢FW‡E7G–ÆR†föçEvV–v‡C¢föçEvV–v‡Bçss’ÀĞ¢’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢‚’ÀĞ¢FW‡B†ÖW76vRÂFW‡DÆ–vã¢FW‡DÆ–vâæ6VçFW"’ÀĞ¢6öç7B6—¦VD&÷‚††V–v‡C¢b’ÀĞ¢f–ÆÆVD'WGFöâæ–6öâ€Ğ¢öå&W76VC¢öå&WG'’ÀĞ¢–6öã¢6öç7B–6öâ„–6öç2ç&Vg&W6‚’ÀĞ¢Æ&VÃ¢FW‡B„ÇVæ÷&Æö6Æ—¦F–öâçFW‡B‚}	ıí--í-Âr’’ÀĞ¢’ÀĞ¢ÒÀĞ¢’ÀĞ¢’ÀĞ¢“°Ğ¢ĞĞ§ĞĞ
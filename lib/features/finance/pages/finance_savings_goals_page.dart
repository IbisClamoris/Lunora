import 'package:flutter/material.dart';
import 'package:lunora/core/localization/lunora_localization.dart';
import 'package:lunora/features/finance/models/finance_savings_goal.dart';
import 'package:lunora/features/finance/repositories/finance_repository.dart';

class FinanceSavingsGoalsPage extends StatefulWidget {
  const FinanceSavingsGoalsPage({super.key});
  @override State<FinanceSavingsGoalsPage> createState() => _FinanceSavingsGoalsPageState();
}

class _FinanceSavingsGoalsPageState extends State<FinanceSavingsGoalsPage> {
  final _repo = FinanceRepository.instance;
  List<FinanceSavingsGoal> _goals = [];
  bool _loading = true;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() => _loading = true);
    try { final rows = await _repo.getSavingsGoals(); if (mounted) setState(() { _goals = rows; _loading = false; }); }
    catch (_) { if (mounted) setState(() => _loading = false); }
  }
  String _money(int minor, String currency) => (minor / 100).toStringAsFixed(2) + ' ' + currency;
  Future<void> _edit({FinanceSavingsGoal? goal}) async {
    final title = TextEditingController(text: goal?.title ?? '');
    final target = TextEditingController(text: goal == null ? '' : (goal.targetAmountMinor / 100).toStringAsFixed(2));
    final saved = TextEditingController(text: goal == null ? '0' : (goal.savedAmountMinor / 100).toStringAsFixed(2));
    final currency = TextEditingController(text: goal?.currency ?? 'RUB');
    final result = await showDialog<List<String>>(context: context, builder: (context) => AlertDialog(
      title: Text(LunoraLocalization.text(goal == null ? 'Новая цель накопления' : 'Изменить цель')),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: InputDecoration(labelText: LunoraLocalization.text('Название'))),
        TextField(controller: target, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: LunoraLocalization.text('Целевая сумма'))),
        TextField(controller: saved, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: LunoraLocalization.text('Уже накоплено'))),
        TextField(controller: currency, decoration: InputDecoration(labelText: LunoraLocalization.text('Валюта'))),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(LunoraLocalization.text('Отмена'))),
        FilledButton(onPressed: () {
          final t = double.tryParse(target.text.replaceAll(',', '.'));
          final s = double.tryParse(saved.text.replaceAll(',', '.'));
          if (title.text.trim().isEmpty || t == null || t <= 0 || s == null || s < 0 || currency.text.trim().isEmpty) return;
          Navigator.pop(context, [title.text.trim(), (t * 100).round().toString(), (s * 100).round().toString(), currency.text.trim().toUpperCase()]);
        }, child: Text(LunoraLocalization.text('Сохранить'))),
      ],
    ));
    title.dispose(); target.dispose(); saved.dispose(); currency.dispose();
    if (result == null) return;
    if (goal == null) {
      await _repo.createSavingsGoal(title: result[0], targetAmountMinor: int.parse(result[1]), savedAmountMinor: int.parse(result[2]), currency: result[3], sortOrder: _goals.length);
    } else {
      await _repo.updateSavingsGoal(goal.copyWith(title: result[0], targetAmountMinor: int.parse(result[1]), savedAmountMinor: int.parse(result[2]), currency: result[3]));
    }
    await _load();
  }
  Future<void> _deposit(FinanceSavingsGoal goal) async {
    final amount = TextEditingController();
    final value = await showDialog<int>(context: context, builder: (context) => AlertDialog(
      title: Text(LunoraLocalization.text('Пополнить накопления')),
      content: TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: LunoraLocalization.text('Сумма'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(LunoraLocalization.text('Отмена'))),
        FilledButton(onPressed: () { final n = double.tryParse(amount.text.replaceAll(',', '.')); if (n != null && n > 0) Navigator.pop(context, (n * 100).round()); }, child: Text(LunoraLocalization.text('Пополнить'))),
      ],
    ));
    amount.dispose(); if (value == null) return;
    await _repo.updateSavingsGoal(goal.copyWith(savedAmountMinor: goal.savedAmountMinor + value)); await _load();
  }
  Future<void> _delete(FinanceSavingsGoal goal) async {
    final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text(LunoraLocalization.text('Удалить цель?')), content: Text(goal.title),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text(LunoraLocalization.text('Отмена'))), FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(LunoraLocalization.text('Удалить')))],
    ));
    if (yes == true) { await _repo.deleteSavingsGoal(goal.id); await _load(); }
  }
  @override Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [Expanded(child: Text(LunoraLocalization.text('Цели накопления'), style: Theme.of(context).textTheme.titleLarge)), FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.add), label: Text(LunoraLocalization.text('Добавить')))]),
      const SizedBox(height: 12),
      if (_goals.isEmpty) Card(child: Padding(padding: const EdgeInsets.all(24), child: Text(LunoraLocalization.text('Пока нет целей накопления. Создай первую цель.')))),
      ..._goals.map((goal) => Card(margin: const EdgeInsets.only(bottom: 12), child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(goal.title, style: Theme.of(context).textTheme.titleMedium)), IconButton(onPressed: () => _edit(goal: goal), icon: const Icon(Icons.edit_outlined)), IconButton(onPressed: () => _delete(goal), icon: const Icon(Icons.delete_outline))]),
        LinearProgressIndicator(value: goal.progress, minHeight: 8), const SizedBox(height: 8),
        Row(children: [Expanded(child: Text(_money(goal.savedAmountMinor, goal.currency))), Text((goal.progress * 100).round().toString() + '%'), const SizedBox(width: 8), Text(_money(goal.targetAmountMinor, goal.currency))]),
        const SizedBox(height: 6), Text(LunoraLocalization.text('Осталось: ') + _money(goal.remainingAmountMinor, goal.currency)),
        Align(alignment: Alignment.centerRight, child: OutlinedButton.icon(onPressed: () => _deposit(goal), icon: const Icon(Icons.add_card), label: Text(LunoraLocalization.text('Пополнить')))),
      ])))),
    ]));
  }
}
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/loan.dart';
import '../state/app_controller.dart';
import '../utils/format.dart';

class ExpenseInsightsScreen extends StatefulWidget {
  const ExpenseInsightsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<ExpenseInsightsScreen> createState() => _ExpenseInsightsScreenState();
}

class _ExpenseInsightsScreenState extends State<ExpenseInsightsScreen> {
  bool pieChart = true;

  static const _colors = [
    Color(0xFFE76F51), Color(0xFF2A9D8F), Color(0xFFE9C46A),
    Color(0xFF457B9D), Color(0xFF9B5DE5), Color(0xFFF15BB5),
    Color(0xFF00BBF9), Color(0xFF90BE6D), Color(0xFFFF9F1C),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Expense insights')),
      body: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          if (widget.controller.loading) return const Center(child: CircularProgressIndicator());
          // Rebuild chart values after data changes.
          final grouped = _groupExpenses(widget.controller);
          final chartEntries = grouped.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
          final spent = chartEntries.fold<double>(0, (sum, item) => sum + item.value);
          final unpaidLoans = widget.controller.loans
              .where((loan) => !loan.paid && loan.unpaidCount > 0).toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _summary(context, 'Total expenses', money(widget.controller.totalSpent),
                  '${widget.controller.expenses.length} recorded ${widget.controller.expenses.length == 1 ? 'expense' : 'expenses'}', Icons.account_balance_wallet_outlined),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Spending by category', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Uncategorized expenses are included in Others.', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 12),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, icon: Icon(Icons.pie_chart_outline), label: Text('Pie')),
                        ButtonSegment(value: false, icon: Icon(Icons.bar_chart), label: Text('Bar')),
                      ],
                      selected: {pieChart},
                      onSelectionChanged: (value) => setState(() => pieChart = value.first),
                    ),
                    const SizedBox(height: 16),
                    if (chartEntries.isEmpty)
                      const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Add expenses to see category insights.')))
                    else if (pieChart)
                      Center(child: SizedBox(width: 220, height: 220, child: CustomPaint(painter: _PiePainter(chartEntries.map((e) => e.value).toList(), _colors))))
                    else
                      ...chartEntries.asMap().entries.map((item) {
                        final color = _colors[item.key % _colors.length];
                        final ratio = spent == 0 ? 0.0 : item.value.value / spent;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Expanded(child: Text(item.value.key, maxLines: 1, overflow: TextOverflow.ellipsis)), Text(money(item.value.value), style: const TextStyle(fontWeight: FontWeight.w700))]),
                            const SizedBox(height: 5),
                            ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: ratio, minHeight: 12, color: color, backgroundColor: color.withValues(alpha: .15))),
                          ]),
                        );
                      }),
                    if (chartEntries.isNotEmpty) ...[
                      const Divider(height: 24),
                      ...chartEntries.asMap().entries.map((item) {
                        final color = _colors[item.key % _colors.length];
                        final share = spent == 0 ? 0 : item.value.value / spent * 100;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 10), Expanded(child: Text(item.value.key)), Text('${share.toStringAsFixed(1)}%  ', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)), Text(money(item.value.value), style: const TextStyle(fontWeight: FontWeight.w600))]),
                        );
                      }),
                    ],
                  ]),
                ),
              ),
              const SizedBox(height: 16),
              _summary(context, 'Outstanding', money(widget.controller.totalOutstanding), 'Remaining scheduled loan installments', Icons.pending_actions_outlined),
              if (unpaidLoans.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...unpaidLoans.map((loan) => _loanCard(context, loan)),
              ],
            ],
          );
        },
      ),
    );
  }

  Map<String, double> _groupExpenses(AppController controller) {
    final values = <String, double>{};
    for (final expense in controller.expenses) {
      final category = expense.category.trim().isEmpty ? 'Others' : expense.category.trim();
      String? matched;
      for (final key in values.keys) {
        if (key.toLowerCase() == category.toLowerCase()) {
          matched = key;
          break;
        }
      }
      final key = matched ?? category;
      values[key] = (values[key] ?? 0) + expense.amount;
    }
    return values;
  }

  Widget _summary(BuildContext context, String title, String value, String subtitle, IconData icon) => Card(
    child: ListTile(
      leading: CircleAvatar(backgroundColor: Theme.of(context).colorScheme.primaryContainer, child: Icon(icon, color: Theme.of(context).colorScheme.onPrimaryContainer)),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    ),
  );

  Widget _loanCard(BuildContext context, Loan loan) {
    final remaining = List.generate(loan.tenureMonths, (i) => i + 1)
        .where((month) => !loan.isMonthPaid(month))
        .fold<double>(0, (sum, month) => sum + loan.amountForMonth(month));
    final overdue = List.generate(loan.tenureMonths, (i) => i + 1)
        .where((month) => !loan.isMonthPaid(month) && loan.isMonthOverdue(month)).length;
    return Card(child: ListTile(
      leading: const Icon(Icons.request_quote_outlined),
      title: Text(loan.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${loan.unpaidCount} installments remaining${overdue > 0 ? ' • $overdue overdue' : ''}'),
      trailing: Text(money(remaining), style: const TextStyle(fontWeight: FontWeight.w700)),
    ));
  }
}

class _PiePainter extends CustomPainter {
  _PiePainter(this.values, this.colors);
  final List<double> values;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (sum, value) => sum + value);
    if (total <= 0) return;
    final rect = Offset.zero & size;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final sweep = values[i] / total * math.pi * 2;
      canvas.drawArc(rect, start, sweep, true, Paint()..color = colors[i % colors.length]..style = PaintingStyle.fill);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) => values != oldDelegate.values;
}

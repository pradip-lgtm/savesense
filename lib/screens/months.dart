import 'package:flutter/material.dart';
import '../store.dart';

class MonthsScreen extends StatelessWidget {
  final AppData data;
  const MonthsScreen({super.key, required this.data});

  Future<void> _edit(BuildContext context, String? month) async {
    final learned = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(builder: (_) => MonthEditor(data: data, month: month)),
    );
    if (learned != null && learned.isNotEmpty && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('SaveSense learned from this month: ${learned.join(', ')}'),
        duration: const Duration(seconds: 5),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = data.monthKeys.reversed.toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Add month'),
      ),
      body: keys.isEmpty
          ? const Center(
              child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No months yet. Add what you spent last month, per category.', textAlign: TextAlign.center),
            ))
          : ListView(
              padding: const EdgeInsets.only(bottom: 90),
              children: [
                for (final m in keys)
                  ListTile(
                    title: Text(monthLabel(m)),
                    subtitle: Text(data.plans[m] != null
                        ? 'Had a plan of ${rs(data.plans[m]!.planned.values.fold(0.0, (a, b) => a + b))}'
                        : 'No plan'),
                    trailing: Text(rs(data.monthTotal(m)), style: Theme.of(context).textTheme.titleMedium),
                    onTap: () => _edit(context, m),
                  ),
              ],
            ),
    );
  }
}

class MonthEditor extends StatefulWidget {
  final AppData data;
  final String? month;
  const MonthEditor({super.key, required this.data, this.month});
  @override
  State<MonthEditor> createState() => _MonthEditorState();
}

class _MonthEditorState extends State<MonthEditor> {
  late String month;
  final ctrls = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    month = widget.month ?? (d.monthKeys.isEmpty ? monthKey(DateTime.now()) : nextMonth(d.monthKeys.last));
    _fill();
  }

  void _fill() {
    final existing = widget.data.months[month] ?? {};
    for (final c in widget.data.cats) {
      final v = existing[c.id];
      ctrls.putIfAbsent(c.id, () => TextEditingController()).text = v == null ? '' : v.round().toString();
    }
  }

  List<String> _choices() {
    final now = DateTime.now();
    final out = <String>[];
    for (var i = -1; i < 24; i++) {
      out.add(monthKey(DateTime(now.year, now.month - i)));
    }
    if (!out.contains(month)) out.add(month);
    return out;
  }

  double get _total =>
      ctrls.values.fold(0.0, (a, c) => a + (double.tryParse(c.text.trim()) ?? 0));

  Future<void> _save() async {
    final d = widget.data;
    final m = <String, double>{};
    for (final c in d.cats) {
      final v = double.tryParse(ctrls[c.id]!.text.trim());
      if (v != null && v >= 0) m[c.id] = v;
    }
    d.months[month] = m;
    final ev = d.learnFromMonth(month);
    await d.save();
    if (mounted) Navigator.of(context).pop(ev.map((e) => e.category).toList());
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete ${monthLabel(month)}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    widget.data.months.remove(month);
    await widget.data.save();
    if (mounted) Navigator.of(context).pop(<String>[]);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final plan = d.plans[month];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spending for the month'),
        actions: [
          if (d.months.containsKey(month)) IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String>(
          value: month,
          decoration: const InputDecoration(labelText: 'Month', border: OutlineInputBorder()),
          items: [for (final k in _choices()) DropdownMenuItem(value: k, child: Text(monthLabel(k)))],
          onChanged: widget.month != null
              ? null
              : (v) => setState(() {
                    month = v!;
                    _fill();
                  }),
        ),
        if (plan != null)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('This month had a plan. When you save, SaveSense compares and learns.'),
          ),
        const SizedBox(height: 12),
        for (final c in d.cats)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextField(
              controller: ctrls[c.id],
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: c.name,
                prefixText: '₹ ',
                helperText: plan?.planned[c.id] != null ? 'Plan: ${rs(plan!.planned[c.id]!)}' : null,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
        Text('Total: ${rs(_total)}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        FilledButton(onPressed: _save, child: const Text('Save month')),
      ]),
    );
  }
}

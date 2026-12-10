import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../planner.dart';
import '../store.dart';

class SettingsScreen extends StatefulWidget {
  final AppData data;
  const SettingsScreen({super.key, required this.data});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController income, goal;

  @override
  void initState() {
    super.initState();
    income = TextEditingController(text: widget.data.income?.round().toString() ?? '');
    goal = TextEditingController(text: widget.data.goal.round().toString());
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _saveMoney() async {
    widget.data.income = double.tryParse(income.text.trim());
    widget.data.goal = double.tryParse(goal.text.trim()) ?? widget.data.goal;
    await widget.data.save();
    _toast('Saved.');
  }

  Future<void> _editCategory(SpendCategory? c) async {
    final d = widget.data;
    final name = TextEditingController(text: c?.name ?? '');
    int imp = c?.importance ?? 3;
    bool fixed = c?.fixed ?? false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(c == null ? 'New category' : 'Edit category'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            Text('How important to you: $imp (1 easy to cut, 5 keep as it is)'),
            Slider(value: imp.toDouble(), min: 1, max: 5, divisions: 4, onChanged: (v) => setD(() => imp = v.round())),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fixed (rent, EMI)'),
              value: fixed,
              onChanged: (v) => setD(() => fixed = v),
            ),
          ]),
          actions: [
            if (c != null)
              TextButton(
                onPressed: () {
                  d.cats.remove(c);
                  Navigator.pop(ctx, true);
                },
                child: const Text('Delete'),
              ),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    if (c != null && !d.cats.contains(c)) {
      await d.save(); // deleted
      setState(() {});
      return;
    }
    final n = name.text.trim();
    if (n.isEmpty) return;
    if (c == null) {
      final id = 'c${DateTime.now().millisecondsSinceEpoch}';
      d.cats.add(SpendCategory(id, n, imp, fixed: fixed));
    } else {
      final changedImp = c.importance != imp;
      c.name = n;
      c.importance = imp;
      c.fixed = fixed;
      if (changedImp) c.flex = flexByImportance[imp]!; // a new starting point; learning continues from here
    }
    await d.save();
    setState(() {});
  }

  Future<void> _import() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import backup'),
        content: TextField(
          controller: ctrl,
          maxLines: 8,
          decoration: const InputDecoration(hintText: 'Paste the backup text here', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await widget.data.importText(ctrl.text);
    _toast(err ?? 'Backup imported.');
    setState(() {
      income.text = widget.data.income?.round().toString() ?? '';
      goal.text = widget.data.goal.round().toString();
    });
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all data?'),
        content: const Text('Months, plans and everything SaveSense learned will be erased from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete all')),
        ],
      ),
    );
    if (ok == true) await widget.data.resetAll();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final t = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Settings', style: t.headlineSmall),
      const SizedBox(height: 12),
      TextField(
        controller: income,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
            labelText: 'Monthly income (optional)', prefixText: '₹ ', border: OutlineInputBorder()),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: goal,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(
            labelText: 'Savings goal per month', prefixText: '₹ ', border: OutlineInputBorder()),
      ),
      Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _saveMoney, child: const Text('Save'))),
      Text('Lifestyle', style: t.titleMedium),
      const Text('Choosing one resets what was learned to that starting point.'),
      Wrap(spacing: 8, children: [
        for (final name in lifestylePresets.keys)
          ChoiceChip(
            label: Text(name),
            selected: d.lifestyle == name,
            onSelected: (_) async {
              d.applyLifestyle(name);
              await d.save();
              setState(() {});
            },
          ),
      ]),
      const Divider(height: 32),
      Row(children: [
        Expanded(child: Text('Categories', style: t.titleMedium)),
        TextButton.icon(onPressed: () => _editCategory(null), icon: const Icon(Icons.add), label: const Text('Add')),
      ]),
      for (final c in d.cats)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(c.name),
          subtitle: Text(c.fixed ? 'Fixed' : 'Importance ${c.importance} of 5'),
          trailing: const Icon(Icons.edit_outlined),
          onTap: () => _editCategory(c),
        ),
      const Divider(height: 32),
      Text('Your data', style: t.titleMedium),
      const Text('Stored only on this phone. The app has no internet permission.'),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: d.exportText()));
            _toast('Backup copied. Paste it into a note or message to keep it safe.');
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy backup'),
        ),
        OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.paste), label: const Text('Import backup')),
        OutlinedButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.delete_forever_outlined),
          label: const Text('Delete all'),
        ),
      ]),
      const Divider(height: 32),
      Text('About', style: t.titleMedium),
      const Text('SaveSense finds the gentlest plan by gradient descent on a loss function, using a small '
          'autograd engine (engine.dart), and learns your flexibility from what you do. Open source. '
          'A learning demo, not financial advice.'),
    ]);
  }
}

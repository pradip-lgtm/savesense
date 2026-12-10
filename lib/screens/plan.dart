import 'package:flutter/material.dart';
import '../planner.dart';
import '../store.dart';

class PlanScreen extends StatefulWidget {
  final AppData data;
  const PlanScreen({super.key, required this.data});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  Map<String, double>? base, suggested;
  double loss = 0;
  final ctrls = <String, TextEditingController>{};
  bool thinking = false;

  void _suggest() {
    final d = widget.data;
    setState(() => thinking = true);
    // run after the frame so the "thinking" state shows
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final b = d.baseline();
      final res = makePlan(
        base: b,
        flex: {for (final c in d.cats) c.id: c.flex},
        fixed: {for (final c in d.cats) if (c.fixed) c.id},
        needed: d.needed(),
      );
      setState(() {
        base = b;
        suggested = res.cutFraction;
        loss = res.loss;
        for (final c in d.cats) {
          final planned = roundTo50(b[c.id]! * (1 - (res.cutFraction[c.id] ?? 0)));
          ctrls.putIfAbsent(c.id, () => TextEditingController()).text = planned.round().toString();
        }
        thinking = false;
      });
    });
  }

  Future<void> _accept() async {
    final d = widget.data;
    final planned = <String, double>{};
    for (final c in d.cats) {
      planned[c.id] = double.tryParse(ctrls[c.id]!.text.trim()) ?? base![c.id]!;
    }
    final month = d.planMonth();
    final rec = PlanRecord(month, Map.of(base!), Map.of(suggested!), planned);
    final ev = d.learnFromEdits(rec);
    d.plans[month] = rec;
    await d.save();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ev.isEmpty
          ? 'Plan saved for ${monthLabel(month)}.'
          : 'Plan saved. Learned from your edits: ${ev.map((e) => e.category).join(', ')}'),
    ));
    setState(() {
      base = null;
      suggested = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final t = Theme.of(context).textTheme;
    if (d.monthKeys.isEmpty) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Add at least one month of spending first (Months tab).', textAlign: TextAlign.center)));
    }
    final need = d.needed();
    final month = d.planMonth();
    final existing = d.plans[month];
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Plan for ${monthLabel(month)}', style: t.headlineSmall),
      const SizedBox(height: 4),
      Text(need <= 0
          ? 'Your usual spending already meets the goal. Nothing to cut.'
          : 'To reach the goal you need to spend ${rs(need)} less than usual.'),
      if (existing != null) const Text('A plan is already saved for this month; a new one replaces it.'),
      const SizedBox(height: 12),
      if (suggested == null)
        FilledButton.icon(
          onPressed: thinking || need <= 0 ? null : _suggest,
          icon: thinking
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.auto_graph),
          label: const Text('Suggest the gentlest plan'),
        )
      else ...[
        _summary(context, need),
        const SizedBox(height: 8),
        for (final c in d.cats) _row(context, c),
        const SizedBox(height: 8),
        const Text('Change any amount you disagree with. SaveSense learns from your changes.'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: _suggest, child: const Text('Recalculate'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: _accept, child: const Text('Accept plan'))),
        ]),
      ],
    ]);
  }

  Widget _summary(BuildContext context, double need) {
    final cut = widget.data.cats.fold(0.0, (a, c) => a + base![c.id]! * (suggested![c.id] ?? 0));
    final short = need - cut;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Suggested cuts: ${rs(cut)} of ${rs(need)}', style: Theme.of(context).textTheme.titleMedium),
          if (short > need * 0.05)
            Text('Even the maximum gentle cuts fall ${rs(short)} short. Consider a smaller goal or a longer timeline.',
                style: const TextStyle(color: Colors.orange)),
          Text('Final loss: ${loss.toStringAsFixed(3)} (lower is better)', style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
    );
  }

  Widget _row(BuildContext context, SpendCategory c) {
    final b = base![c.id]!;
    final u = suggested![c.id] ?? 0;
    if (b <= 0) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.name, style: Theme.of(context).textTheme.titleSmall),
              Text(c.fixed
                  ? 'Usually ${rs(b)} · fixed'
                  : 'Usually ${rs(b)} · cut ${(u * 100).round()}% (${rs(roundTo50(b * u))})'),
              const SizedBox(height: 4),
              LinearProgressIndicator(value: u / kMaxCut),
            ]),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 110,
            child: TextField(
              controller: ctrls[c.id],
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(prefixText: '₹ ', isDense: true, border: OutlineInputBorder()),
            ),
          ),
        ]),
      ),
    );
  }
}

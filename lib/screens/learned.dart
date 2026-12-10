import 'package:flutter/material.dart';
import '../planner.dart';
import '../store.dart';

class LearnedScreen extends StatelessWidget {
  final AppData data;
  const LearnedScreen({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cats = [...data.cats]..sort((a, b) => b.flex.compareTo(a.flex));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('What SaveSense learned about you', style: t.headlineSmall),
      const SizedBox(height: 4),
      const Text('Flexibility = how easily you cut a category. It starts from your lifestyle and changes every '
          'time you edit a plan or enter a month that had a plan.'),
      const SizedBox(height: 12),
      for (final c in cats)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(c.name)),
              Text(c.fixed ? 'fixed' : _word(c.flex), style: t.bodySmall),
            ]),
            const SizedBox(height: 4),
            LinearProgressIndicator(value: c.fixed ? 0.0 : (c.flex / kFlexMax).clamp(0.0, 1.0).toDouble(), minHeight: 8),
          ]),
        ),
      const Divider(height: 32),
      Text('Learning history', style: t.titleMedium),
      if (data.learnLog.isEmpty)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text('Nothing learned yet. Accept a plan, then enter that month\'s spending.'),
        ),
      for (final e in data.learnLog.take(50))
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: Icon(e.after > e.before ? Icons.trending_up : Icons.trending_down,
              color: e.after > e.before ? Colors.green : Colors.orange),
          title: Text('${e.category}: ${e.before.toStringAsFixed(2)} → ${e.after.toStringAsFixed(2)}'),
          subtitle: Text('${monthLabel(e.when)} · ${e.reason}'),
        ),
    ]);
  }

  String _word(double f) {
    if (f >= 1.5) return 'very easy to cut';
    if (f >= 0.9) return 'easy to cut';
    if (f >= 0.5) return 'some flexibility';
    if (f >= 0.25) return 'hard to cut';
    return 'very hard to cut';
  }
}

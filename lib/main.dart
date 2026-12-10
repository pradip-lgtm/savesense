// SaveSense — an offline app that finds the gentlest way to reach a savings goal,
// using a loss function, backward() and gradient descent (see engine.dart and planner.dart).
// No internet permission, no server, no account: data stays on this phone.
import 'package:flutter/material.dart';
import 'store.dart';
import 'screens/months.dart';
import 'screens/plan.dart';
import 'screens/learned.dart';
import 'screens/settings.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final data = AppData();
  await data.load();
  runApp(SaveSenseApp(data: data));
}

class SaveSenseApp extends StatelessWidget {
  final AppData data;
  const SaveSenseApp({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SaveSense',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1B7F5B), useMaterial3: true),
      darkTheme: ThemeData(
          colorSchemeSeed: const Color(0xFF1B7F5B), brightness: Brightness.dark, useMaterial3: true),
      home: ListenableBuilder(
        listenable: data,
        builder: (context, _) => data.onboarded ? Shell(data: data) : Welcome(data: data),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  final AppData data;
  const Shell({super.key, required this.data});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final pages = [
      HomeScreen(data: d, goTo: (i) => setState(() => tab = i)),
      MonthsScreen(data: d),
      PlanScreen(data: d),
      LearnedScreen(data: d),
      SettingsScreen(data: d),
    ];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.calendar_month_outlined), label: 'Months'),
          NavigationDestination(icon: Icon(Icons.auto_graph), label: 'Plan'),
          NavigationDestination(icon: Icon(Icons.psychology_outlined), label: 'Learned'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Settings'),
        ],
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  final AppData data;
  final void Function(int) goTo;
  const HomeScreen({super.key, required this.data, required this.goTo});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final keys = data.monthKeys;
    final last = keys.isEmpty ? null : keys.last;
    final spent = last == null ? 0.0 : data.monthTotal(last);
    final plan = last == null ? null : data.plans[last];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('SaveSense', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
        const Text('Offline. Your data never leaves this phone.'),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(data.income == null ? 'Goal: cut ${rs(data.goal)} a month' : 'Goal: save ${rs(data.goal)} a month',
                  style: t.titleMedium),
              const SizedBox(height: 8),
              if (last == null)
                const Text('Add your first month of spending to begin.')
              else ...[
                Text('${monthLabel(last)}: spent ${rs(spent)}', style: t.bodyLarge),
                if (data.income != null)
                  Text('Saved ${rs(data.income! - spent)} of the ${rs(data.goal)} goal',
                      style: t.bodyLarge?.copyWith(
                          color: data.income! - spent >= data.goal ? Colors.green : Colors.orange)),
                if (data.income != null) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                      value: data.goal <= 0 ? 1.0 : ((data.income! - spent) / data.goal).clamp(0.0, 1.0).toDouble()),
                ],
                if (plan != null) ...[
                  const SizedBox(height: 8),
                  Text('Plan for this month: ${rs(plan.planned.values.fold(0.0, (a, b) => a + b))}'),
                ],
              ],
            ]),
          ),
        ),
        const SizedBox(height: 8),
        _Step(n: 1, text: 'Enter each month\'s spending', button: 'Months', onTap: () => goTo(1)),
        _Step(n: 2, text: 'Get the gentlest plan to reach your goal', button: 'Plan', onTap: () => goTo(2)),
        _Step(n: 3, text: 'Accept or edit it. Next month SaveSense learns what fits you.',
            button: 'Learned', onTap: () => goTo(3)),
        const SizedBox(height: 16),
        Text(
          'How it works: the plan is found by gradient descent on a loss = "distance from your goal" + '
          '"how much each change hurts you". After each month it learns how easily you cut each category. '
          'A learning demo, not financial advice.',
          style: t.bodySmall,
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final int n;
  final String text, button;
  final VoidCallback onTap;
  const _Step({required this.n, required this.text, required this.button, required this.onTap});
  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: CircleAvatar(child: Text('$n')),
          title: Text(text),
          trailing: TextButton(onPressed: onTap, child: Text(button)),
        ),
      );
}

class Welcome extends StatefulWidget {
  final AppData data;
  const Welcome({super.key, required this.data});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  final income = TextEditingController();
  final goal = TextEditingController(text: '10000');
  String lifestyle = 'Balanced';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Text('Welcome to SaveSense', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text('It suggests the gentlest changes to reach your savings goal, and learns what suits you '
              'month by month. It works fully offline: no internet, no account, nothing leaves your phone.'),
          const SizedBox(height: 20),
          TextField(
            controller: income,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Monthly income (optional)', prefixText: '₹ ', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: goal,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
                labelText: 'Savings goal per month',
                helperText: 'Without income: how much less you want to spend each month',
                prefixText: '₹ ',
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          Text('Your lifestyle', style: t.titleMedium),
          Wrap(
            spacing: 8,
            children: [
              for (final name in lifestylePresets.keys)
                ChoiceChip(label: Text(name), selected: lifestyle == name, onSelected: (_) => setState(() => lifestyle = name)),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () async {
              final d = widget.data;
              d.income = double.tryParse(income.text.trim());
              d.goal = double.tryParse(goal.text.trim()) ?? 10000;
              d.applyLifestyle(lifestyle);
              d.onboarded = true;
              await d.save();
            },
            child: const Text('Start'),
          ),
          const SizedBox(height: 12),
          const Text('A learning demo of gradient descent, not financial advice.', textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

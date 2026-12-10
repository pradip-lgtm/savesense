// Run with: flutter test
// Same checks as brain/test_planner.py, so the Dart brain matches the Python one.
import 'package:flutter_test/flutter_test.dart';
import 'package:savesense/engine.dart';
import 'package:savesense/planner.dart';

void main() {
  test('engine: gradients of a*a + a', () {
    final a = Value(3.0);
    final c = a * a + a;
    c.backward();
    expect(c.data, 12.0);
    expect(a.grad, 7.0);
  });

  final base = {'rent': 18000.0, 'groceries': 7200.0, 'eating_out': 4100.0, 'transport': 2600.0, 'shopping': 3500.0};
  final imp = {'rent': 5, 'groceries': 4, 'eating_out': 2, 'transport': 3, 'shopping': 1};
  Map<String, double> flex0() => {for (final c in base.keys) c: flexByImportance[imp[c]]!};

  test('plan: reaches the goal gently, never touches fixed', () {
    final r = makePlan(base: base, flex: flex0(), fixed: {'rent'}, needed: 5400);
    final u = r.cutFraction;
    final total = base.keys.fold(0.0, (a, c) => a + base[c]! * u[c]!);
    expect(u['rent'], 0.0);
    expect((total - 5400).abs() < 150, true);
    expect(u['shopping']! > u['eating_out']! && u['eating_out']! > u['transport']! && u['transport']! > u['groceries']!, true);
  });

  test('learn: follows what the person really did', () {
    final flex = flex0();
    final u = makePlan(base: base, flex: flex, fixed: {'rent'}, needed: 5400).cutFraction;
    final actual = {for (final c in base.keys) c: base[c]! * (1 - u[c]!)};
    actual['eating_out'] = base['eating_out']! * 0.40;
    actual['shopping'] = base['shopping']!;
    final before = Map.of(flex);
    learn(flex: flex, base: base, suggested: u, actual: actual);
    expect(flex['eating_out']! > before['eating_out']!, true);
    expect(flex['shopping']! < before['shopping']!, true);
  });
}

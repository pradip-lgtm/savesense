// planner.dart — the SaveSense brain (same logic as brain/planner.py, which has the tests).
//
// PLAN: pick a cut fraction u[c] for every category (0 = no change, 0.3 = spend 30% less).
//   loss = W * relu(1 - totalCut / needed)^2            -> still short of the savings goal?
//        + sum_c u[c]^2 * (base[c] / needed) / flex[c]   -> how much changing this habit hurts
//   Gradient descent on u (step scaled per category), kept inside [0, maxCut].
//
// LEARN: after a month, compare what was really cut with what was suggested and take one
//   gradient step on log(flex[c]), so the next plan fits the person better.
import 'dart:math' as math;
import 'engine.dart';

const Map<int, double> flexByImportance = {1: 2.0, 2: 1.2, 3: 0.7, 4: 0.35, 5: 0.15};
const double kW = 30.0;
const double kMaxCut = 0.70;
const double kFlexMin = 0.05, kFlexMax = 5.0;

class PlanResult {
  final Map<String, double> cutFraction;
  final double loss;
  PlanResult(this.cutFraction, this.loss);
}

PlanResult makePlan({
  required Map<String, double> base,
  required Map<String, double> flex,
  required Set<String> fixed,
  required double needed,
  int iters = 300,
  double lr = 0.5,
}) {
  final u = {for (final c in base.keys) c: 0.0};
  final cats = base.keys.where((c) => base[c]! > 0).toList();
  if (needed <= 0 || cats.isEmpty) return PlanResult(u, 0.0);
  final s = needed;
  final umax = {for (final c in cats) c: fixed.contains(c) ? 0.0 : kMaxCut};
  final Map<String, double> curv = {
    for (final c in cats)
      c: (2 * base[c]! / s / flex[c]! + 2 * kW * math.pow(base[c]! / s, 2)).toDouble()
  };
  double lastLoss = 0.0;
  for (var it = 0; it < iters; it++) {
    final vs = {for (final c in cats) c: Value(u[c]!)};
    var cut = Value(0.0);
    for (final c in cats) {
      cut = cut + vs[c]! * (base[c]! / s);
    }
    final gap = (Value(1.0) - cut).relu();
    var loss = gap * gap * kW;
    for (final c in cats) {
      loss = loss + vs[c]! * vs[c]! * (base[c]! / s / flex[c]!);
    }
    loss.backward();
    for (final c in cats) {
      final next = u[c]! - lr * vs[c]!.grad / curv[c]!;
      u[c] = math.min(umax[c]!, math.max(0.0, next));
    }
    lastLoss = loss.data;
  }
  return PlanResult(u, lastLoss);
}

class FlexChange {
  final String category;
  final double before, after;
  FlexChange(this.category, this.before, this.after);
}

/// One learning step. suggested = cut fractions the plan proposed, actual = rupees really spent
/// (or planned by the person, when they edit the suggestion). Returns the changes; updates [flex].
List<FlexChange> learn({
  required Map<String, double> flex,
  required Map<String, double> base,
  required Map<String, double> suggested,
  required Map<String, double> actual,
  double rate = 0.5,
}) {
  final changes = <FlexChange>[];
  suggested.forEach((c, sug) {
    final b = base[c] ?? 0;
    if (!actual.containsKey(c) || b <= 0 || !flex.containsKey(c)) return;
    final observed = ((b - actual[c]!) / b).clamp(-0.5, 1.0).toDouble();
    if (sug <= 0 && observed <= 0) return;
    final step = (rate * (observed - sug) / (sug + 0.05)).clamp(-0.7, 0.7).toDouble();
    final before = flex[c]!;
    final after = (before * math.exp(step)).clamp(kFlexMin, kFlexMax).toDouble();
    if ((after - before).abs() > 1e-9) {
      flex[c] = after;
      changes.add(FlexChange(c, before, after));
    }
  });
  return changes;
}

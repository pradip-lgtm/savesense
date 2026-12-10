"""SaveSense planner and learner (reference version; lib/planner.dart is the same logic in Dart).

Plan: choose a cut fraction u[c] (0 = no change, 0.3 = spend 30% less) for every category.
    loss = W * relu(1 - total_cut / needed)^2              # still short of the goal?
         + sum_c  u[c]^2 * (base[c] / needed) / flex[c]     # how much it hurts to change habits
Gradient descent (step scaled per category) on u, kept inside [0, max_cut[c]].
The optimum cuts big, flexible categories most: u[c] grows with flex[c].

Learn: after a month, compare what the person actually cut with what was suggested,
and take one gradient step on log(flex[c]) so the next plan fits them better.
"""
import math
from engine import Value

FLEX_BY_IMPORTANCE = {1: 2.0, 2: 1.2, 3: 0.7, 4: 0.35, 5: 0.15}
W = 30.0
MAX_CUT = 0.70
FLEX_MIN, FLEX_MAX = 0.05, 5.0


def plan(base, flex, fixed, needed, iters=300, lr=0.5):
    """base/flex/fixed: dicts by category. Returns (cut_fraction dict, final loss)."""
    cats = [c for c in base if base[c] > 0]
    u = {c: 0.0 for c in base}
    if needed <= 0 or not cats:
        return u, 0.0
    umax = {c: 0.0 if fixed.get(c) else MAX_CUT for c in cats}
    S = float(needed)
    curv = {c: 2 * base[c] / S / flex[c] + 2 * W * (base[c] / S) ** 2 for c in cats}
    loss = None
    for _ in range(iters):
        vs = {c: Value(u[c]) for c in cats}
        cut = Value(0.0)
        for c in cats:
            cut = cut + vs[c] * (base[c] / S)
        gap = (1.0 - cut).relu()
        loss = gap * gap * W
        for c in cats:
            loss = loss + vs[c] * vs[c] * (base[c] / S / flex[c])
        loss.backward()
        for c in cats:
            u[c] = min(umax[c], max(0.0, u[c] - lr * vs[c].grad / curv[c]))
    return u, loss.data


def learn(flex, base, suggested, actual, rate=0.5):
    """One learning step. suggested: cut fractions the plan proposed; actual: amounts really spent.
    Returns new flex dict and a list of (category, old, new) changes."""
    new = dict(flex)
    changes = []
    for c, s in suggested.items():
        if c not in actual or base.get(c, 0) <= 0:
            continue
        observed = max(-0.5, min(1.0, (base[c] - actual[c]) / base[c]))
        if s <= 0 and observed <= 0:
            continue
        step = rate * (observed - s) / (s + 0.05)          # gradient of (observed - s)^2 on log(flex), scaled
        step = max(-0.7, min(0.7, step))
        f = min(FLEX_MAX, max(FLEX_MIN, flex[c] * math.exp(step)))
        if abs(f - flex[c]) > 1e-9:
            changes.append((c, flex[c], f))
        new[c] = f
    return new, changes

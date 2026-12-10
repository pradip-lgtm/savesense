from planner import plan, learn, FLEX_BY_IMPORTANCE as F

base = {"rent": 18000, "groceries": 7200, "eating_out": 4100, "transport": 2600, "shopping": 3500}
imp = {"rent": 5, "groceries": 4, "eating_out": 2, "transport": 3, "shopping": 1}
fixed = {"rent": True}
flex = {c: F[imp[c]] for c in base}

u, loss = plan(base, flex, fixed, 5400)
cuts = {c: round(base[c] * u[c]) for c in base}
print("cuts", cuts, "total", sum(cuts.values()))
assert cuts["rent"] == 0
assert abs(sum(cuts.values()) - 5400) < 150
assert u["shopping"] > u["eating_out"] > u["transport"] > u["groceries"] > 0   # more flexible -> bigger share cut

u0, _ = plan(base, flex, fixed, 0)
assert all(v == 0 for v in u0.values())

u_big, _ = plan(base, flex, fixed, 50000)            # impossible goal: everything at its maximum
assert abs(u_big["shopping"] - 0.70) < 1e-9 and u_big["rent"] == 0

# the person cut eating out far more than suggested, and shopping not at all
actual = {c: base[c] * (1 - u[c]) for c in base}
actual["eating_out"] = base["eating_out"] * 0.40
actual["shopping"] = base["shopping"]
new, ch = learn(flex, base, u, actual)
print("learned", [(c, round(a, 2), round(b, 2)) for c, a, b in ch])
assert new["eating_out"] > flex["eating_out"] and new["shopping"] < flex["shopping"]
u2, _ = plan(base, new, fixed, 5400)
assert u2["eating_out"] > u["eating_out"] and u2["shopping"] < u["shopping"]
print("next plan", {c: round(base[c] * u2[c]) for c in base})
print("ALL PASS")

// store.dart — the app's data, kept only on this phone (shared_preferences), plus small helpers.
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'planner.dart';

class SpendCategory {
  String id;
  String name;
  int importance; // 1 = easy to cut ... 5 = very important to me
  bool fixed; // rent, EMI: cannot change month to month
  double flex; // learned: how easily this person cuts this category

  SpendCategory(this.id, this.name, this.importance, {this.fixed = false, double? flex})
      : flex = flex ?? flexByImportance[importance]!;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'importance': importance, 'fixed': fixed, 'flex': flex};

  static SpendCategory fromJson(Map<String, dynamic> j) => SpendCategory(
        j['id'] as String,
        j['name'] as String,
        (j['importance'] as num).toInt(),
        fixed: j['fixed'] as bool? ?? false,
        flex: (j['flex'] as num?)?.toDouble(),
      );
}

/// An accepted plan for one month: what the brain suggested and what the person agreed to.
class PlanRecord {
  final String month;
  final Map<String, double> base;
  final Map<String, double> suggested; // cut fractions
  final Map<String, double> planned; // rupees the person agreed to
  bool learned; // already learned from this month's actual spending?

  PlanRecord(this.month, this.base, this.suggested, this.planned, {this.learned = false});

  Map<String, dynamic> toJson() =>
      {'month': month, 'base': base, 'suggested': suggested, 'planned': planned, 'learned': learned};

  static Map<String, double> _m(dynamic x) =>
      (x as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble()));

  static PlanRecord fromJson(Map<String, dynamic> j) => PlanRecord(
        j['month'] as String,
        _m(j['base']),
        _m(j['suggested']),
        _m(j['planned']),
        learned: j['learned'] as bool? ?? false,
      );
}

class LearnEvent {
  final String when; // month key
  final String category;
  final double before, after;
  final String reason;
  LearnEvent(this.when, this.category, this.before, this.after, this.reason);

  Map<String, dynamic> toJson() =>
      {'when': when, 'category': category, 'before': before, 'after': after, 'reason': reason};

  static LearnEvent fromJson(Map<String, dynamic> j) => LearnEvent(
        j['when'] as String,
        j['category'] as String,
        (j['before'] as num).toDouble(),
        (j['after'] as num).toDouble(),
        j['reason'] as String,
      );
}

class AppData extends ChangeNotifier {
  static const _key = 'savesense_v1';

  double? income; // optional
  double goal = 10000; // monthly savings goal (or monthly cut target when income is not given)
  String lifestyle = 'Balanced';
  List<SpendCategory> cats = defaultCategories();
  Map<String, Map<String, double>> months = {}; // "2026-12" -> category id -> rupees
  Map<String, PlanRecord> plans = {}; // month -> accepted plan
  List<LearnEvent> learnLog = [];
  bool onboarded = false;

  static List<SpendCategory> defaultCategories() => [
        SpendCategory('rent', 'Rent / EMI', 5, fixed: true),
        SpendCategory('groceries', 'Groceries', 4),
        SpendCategory('bills', 'Bills & utilities', 4),
        SpendCategory('health', 'Health & medicines', 5),
        SpendCategory('transport', 'Transport & fuel', 3),
        SpendCategory('eating_out', 'Eating out & delivery', 2),
        SpendCategory('shopping', 'Shopping', 2),
        SpendCategory('fun', 'Entertainment & OTT', 2),
        SpendCategory('other', 'Other', 3),
      ];

  SpendCategory? cat(String id) {
    for (final c in cats) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<String> get monthKeys => months.keys.toList()..sort();

  double monthTotal(String m) => (months[m] ?? {}).values.fold(0.0, (a, b) => a + b);

  /// Usual spending per category: average of the last (up to) 3 entered months.
  Map<String, double> baseline() {
    final keys = monthKeys;
    final last = keys.length > 3 ? keys.sublist(keys.length - 3) : keys;
    final out = <String, double>{};
    for (final c in cats) {
      if (last.isEmpty) {
        out[c.id] = 0;
        continue;
      }
      double t = 0;
      for (final m in last) {
        t += months[m]![c.id] ?? 0;
      }
      out[c.id] = t / last.length;
    }
    return out;
  }

  /// The month the next plan is for: the month after the latest entered one (or this month).
  String planMonth() {
    final keys = monthKeys;
    if (keys.isEmpty) return monthKey(DateTime.now());
    return nextMonth(keys.last);
  }

  /// Rupees per month that must be saved on top of what the usual spending already saves.
  double needed() {
    final base = baseline().values.fold(0.0, (a, b) => a + b);
    if (income == null) return goal; // no income given: goal means "cut this much per month"
    final nowSaving = income! - base;
    return goal - nowSaving > 0 ? goal - nowSaving : 0;
  }

  // ---- learning ----
  List<LearnEvent> learnFromMonth(String m) {
    final p = plans[m];
    final actual = months[m];
    if (p == null || actual == null || p.learned) return [];
    final flex = {for (final c in cats) c.id: c.flex};
    final ch = learn(flex: flex, base: p.base, suggested: p.suggested, actual: actual, rate: 0.5);
    p.learned = true;
    return _apply(ch, m, 'actual spending vs. the plan');
  }

  List<LearnEvent> learnFromEdits(PlanRecord p) {
    final flex = {for (final c in cats) c.id: c.flex};
    final ch = learn(flex: flex, base: p.base, suggested: p.suggested, actual: p.planned, rate: 0.3);
    return _apply(ch, p.month, 'you changed the suggestion');
  }

  List<LearnEvent> _apply(List<FlexChange> ch, String m, String reason) {
    final ev = <LearnEvent>[];
    for (final x in ch) {
      final c = cat(x.category);
      if (c == null) continue;
      c.flex = x.after;
      final e = LearnEvent(m, c.name, x.before, x.after, reason);
      ev.add(e);
      learnLog.insert(0, e);
    }
    if (learnLog.length > 200) learnLog = learnLog.sublist(0, 200);
    return ev;
  }

  void applyLifestyle(String name) {
    lifestyle = name;
    final p = lifestylePresets[name] ?? {};
    for (final c in cats) {
      c.importance = p[c.id] ?? defaultCategories().firstWhere((d) => d.id == c.id, orElse: () => c).importance;
      c.flex = flexByImportance[c.importance]!;
    }
  }

  // ---- saving / loading ----
  Map<String, dynamic> toJson() => {
        'version': 1,
        'income': income,
        'goal': goal,
        'lifestyle': lifestyle,
        'onboarded': onboarded,
        'cats': cats.map((c) => c.toJson()).toList(),
        'months': months,
        'plans': plans.map((k, v) => MapEntry(k, v.toJson())),
        'learnLog': learnLog.map((e) => e.toJson()).toList(),
      };

  void fromJson(Map<String, dynamic> j) {
    income = (j['income'] as num?)?.toDouble();
    goal = (j['goal'] as num?)?.toDouble() ?? 10000;
    lifestyle = j['lifestyle'] as String? ?? 'Balanced';
    onboarded = j['onboarded'] as bool? ?? true;
    cats = ((j['cats'] as List?) ?? [])
        .map((e) => SpendCategory.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (cats.isEmpty) cats = defaultCategories();
    months = ((j['months'] as Map?) ?? {}).map((k, v) => MapEntry(
        k as String, (v as Map).map((a, b) => MapEntry(a as String, (b as num).toDouble()))));
    plans = ((j['plans'] as Map?) ?? {}).map(
        (k, v) => MapEntry(k as String, PlanRecord.fromJson(Map<String, dynamic>.from(v as Map))));
    learnLog = ((j['learnLog'] as List?) ?? [])
        .map((e) => LearnEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw != null && raw.isNotEmpty) {
      try {
        fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        // damaged data: start fresh rather than crash
      }
    }
    notifyListeners();
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(toJson()));
    notifyListeners();
  }

  String exportText() => const JsonEncoder.withIndent('  ').convert(toJson());

  /// Returns null if ok, else the problem.
  Future<String?> importText(String text) async {
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      if (j['cats'] == null || j['months'] == null) return 'This is not a SaveSense backup.';
      fromJson(j);
      onboarded = true;
      await save();
      return null;
    } catch (e) {
      return 'Could not read the backup: $e';
    }
  }

  Future<void> resetAll() async {
    income = null;
    goal = 10000;
    lifestyle = 'Balanced';
    cats = defaultCategories();
    months = {};
    plans = {};
    learnLog = [];
    onboarded = false;
    await save();
  }
}

/// Lifestyle presets: how important each category is (1 easy to cut ... 5 keep as it is).
const Map<String, Map<String, int>> lifestylePresets = {
  'Balanced': {},
  'Foodie': {'eating_out': 4, 'groceries': 4, 'shopping': 2, 'fun': 2},
  'Traveller': {'transport': 4, 'fun': 3, 'shopping': 1, 'eating_out': 2},
  'Family first': {'groceries': 5, 'health': 5, 'bills': 5, 'fun': 2, 'shopping': 2},
  'Super saver': {'eating_out': 1, 'shopping': 1, 'fun': 1, 'other': 2, 'transport': 2},
};

// ---- small helpers ----
String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

String nextMonth(String key) {
  final y = int.parse(key.substring(0, 4)), m = int.parse(key.substring(5, 7));
  return m == 12 ? '${y + 1}-01' : '$y-${(m + 1).toString().padLeft(2, '0')}';
}

const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String monthLabel(String key) {
  final y = key.substring(0, 4), m = int.parse(key.substring(5, 7));
  return '${_monthNames[m - 1]} $y';
}

/// Rupees with Indian grouping: 1234567 -> "Rs 12,34,567".
String rs(double v) {
  final neg = v < 0;
  final s = v.abs().round().toString();
  String out;
  if (s.length <= 3) {
    out = s;
  } else {
    final last3 = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last3';
  }
  return '${neg ? '-' : ''}₹$out';
}

double roundTo50(double v) => (v / 50).round() * 50.0;

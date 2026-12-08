import 'rule.dart';

/// Fakta turunan dianggap berlaku bila CF-nya minimal sebesar ini.
const double kMinCf = 0.2;

/// Satu aturan yang aktif, beserta CF hasilnya dan fakta yang dipakai.
class FiredRule {
  const FiredRule({
    required this.rule,
    required this.cf,
    required this.usedFacts,
  });

  final Rule rule;

  /// CF kesimpulan dari aturan ini = rule.cf x min(CF kondisi).
  final double cf;

  /// Nilai fakta yang memicu aturan (fakta masukan atau turunan).
  final Map<String, Object> usedFacts;
}

/// Hasil inferensi: kesimpulan beserta jejak penjelasannya.
class InferenceResult {
  const InferenceResult({
    required this.conclusions,
    required this.fired,
    required this.facts,
  });

  /// Fakta turunan -> CF gabungan.
  final Map<String, double> conclusions;
  final List<FiredRule> fired;

  /// Fakta masukan yang dipakai.
  final Map<String, Object> facts;

  double cfOf(String fact) => conclusions[fact] ?? 0.0;

  bool holds(String fact, {double minCf = kMinCf}) => cfOf(fact) >= minCf;

  /// Aturan yang menghasilkan [fact], untuk fasilitas penjelasan ("kenapa").
  List<FiredRule> whyFact(String fact) =>
      fired.where((f) => f.rule.conclusionFact == fact).toList();
}

/// Mesin inferensi forward chaining dengan certainty factor.
///
/// - Kondisi digabung dengan AND; CF kondisi = min dari CF tiap kondisi.
/// - Fakta masukan (sensor/pengaturan) ber-CF 1.0. Fakta turunan memakai CF
///   gabungannya dan harus >= [kMinCf].
/// - Beberapa aturan untuk kesimpulan yang sama digabung:
///   cf = cf1 + cf2 x (1 - cf1).
/// - Fakta yang tidak ada dianggap tidak diketahui, sehingga aturan yang
///   memerlukannya tidak aktif. Negasi (fakta turunan == false) tidak didukung.
class InferenceEngine {
  InferenceEngine(this.rules, {this.maxIterations = 20});

  final List<Rule> rules;
  final int maxIterations;

  InferenceResult run(Map<String, Object> facts) {
    var derived = <String, double>{};
    var fired = <FiredRule>[];

    for (var i = 0; i < maxIterations; i++) {
      final nextFired = <FiredRule>[];
      final next = <String, double>{};

      for (final rule in rules) {
        final used = <String, Object>{};
        final c = _conditionCf(rule, facts, derived, used);
        if (c == null) continue;
        final cf = rule.cf * c;
        nextFired.add(FiredRule(rule: rule, cf: cf, usedFacts: used));
        final old = next[rule.conclusionFact] ?? 0.0;
        next[rule.conclusionFact] = old + cf * (1 - old);
      }

      fired = nextFired;
      final stable = _sameMap(derived, next);
      derived = next;
      if (stable) break;
    }

    return InferenceResult(
      conclusions: derived,
      fired: fired,
      facts: Map<String, Object>.unmodifiable(facts),
    );
  }

  /// Mengembalikan CF kondisi (min), atau null bila ada kondisi tak terpenuhi.
  double? _conditionCf(
    Rule rule,
    Map<String, Object> facts,
    Map<String, double> derived,
    Map<String, Object> used,
  ) {
    var minCf = 1.0;
    for (final cond in rule.conditions) {
      final Object left;
      var leftCf = 1.0;
      if (facts.containsKey(cond.fact)) {
        left = facts[cond.fact]!;
      } else if ((derived[cond.fact] ?? 0.0) >= kMinCf) {
        left = true;
        leftCf = derived[cond.fact]!;
      } else {
        return null;
      }

      final Object right;
      if (cond.valueIsFact) {
        final key = cond.value as String;
        if (!facts.containsKey(key)) return null;
        right = facts[key]!;
      } else {
        right = cond.value;
      }

      if (!_compare(cond.op, left, right)) return null;
      used[cond.fact] = left;
      if (cond.valueIsFact) used[cond.value as String] = right;
      if (leftCf < minCf) minCf = leftCf;
    }
    return minCf;
  }

  bool _compare(Op op, Object left, Object right) {
    if (left is num && right is num) {
      switch (op) {
        case Op.lt:
          return left < right;
        case Op.lte:
          return left <= right;
        case Op.gt:
          return left > right;
        case Op.gte:
          return left >= right;
        case Op.eq:
          return left == right;
        case Op.neq:
          return left != right;
      }
    }
    switch (op) {
      case Op.eq:
        return left == right;
      case Op.neq:
        return left != right;
      default:
        return false;
    }
  }

  bool _sameMap(Map<String, double> a, Map<String, double> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      final other = b[entry.key];
      if (other == null || (other - entry.value).abs() > 1e-9) return false;
    }
    return true;
  }
}

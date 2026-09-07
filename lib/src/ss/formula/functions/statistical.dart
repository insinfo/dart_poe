// Pure Dart Advanced Statistical Functions for Formula Evaluator
library;

import 'dart:math' as math;
import '../eval_value.dart';

class StatisticalFunctions {
  StatisticalFunctions._();

  static double variance(List<double> ns, {bool sample = true}) {
    final denom = sample ? ns.length - 1 : ns.length;
    if (denom <= 0) throw const FormulaError('#DIV/0!');
    final mean = ns.reduce((a, b) => a + b) / ns.length;
    return ns.fold(0.0, (acc, x) => acc + (x - mean) * (x - mean)) / denom;
  }

  static double stdev(List<double> ns, {bool sample = true}) {
    return math.sqrt(variance(ns, sample: sample));
  }

  static double percentile(List<double> raw, double k,
      {bool inclusive = true}) {
    if (raw.isEmpty) throw const FormulaError('#NUM!');
    final ns = List<double>.from(raw)..sort();
    final n = ns.length;

    if (inclusive) {
      if (k < 0.0 || k > 1.0) throw const FormulaError('#NUM!');
      if (n == 1) return ns.first;
      final index = k * (n - 1);
      final lower = index.floor();
      final fraction = index - lower;
      if (lower >= n - 1) return ns.last;
      return ns[lower] + fraction * (ns[lower + 1] - ns[lower]);
    } else {
      // PERCENTILE.EXC
      if (k <= 0.0 || k >= 1.0) throw const FormulaError('#NUM!');
      final lowerBound = 1.0 / (n + 1);
      final upperBound = n.toDouble() / (n + 1);
      if (k < lowerBound || k > upperBound) throw const FormulaError('#NUM!');
      final index = k * (n + 1) - 1;
      final lower = index.floor();
      final fraction = index - lower;
      if (lower >= n - 1) return ns.last;
      return ns[lower] + fraction * (ns[lower + 1] - ns[lower]);
    }
  }

  static double rank(double value, List<double> ns,
      {int order = 0, bool average = false}) {
    if (!ns.contains(value)) throw const FormulaError('#N/A');
    final sorted = List<double>.from(ns);
    if (order == 0) {
      sorted.sort((a, b) => b.compareTo(a)); // decrescente
    } else {
      sorted.sort((a, b) => a.compareTo(b)); // crescente
    }

    if (!average) {
      return (sorted.indexOf(value) + 1).toDouble();
    } else {
      var sumIndices = 0;
      var count = 0;
      for (var i = 0; i < sorted.length; i++) {
        if (sorted[i] == value) {
          sumIndices += (i + 1);
          count++;
        }
      }
      return sumIndices / count;
    }
  }

  static double correl(List<double> x, List<double> y) {
    if (x.length != y.length || x.isEmpty) throw const FormulaError('#VALUE!');
    final n = x.length;
    final meanX = x.reduce((a, b) => a + b) / n;
    final meanY = y.reduce((a, b) => a + b) / n;

    var num = 0.0;
    var denX = 0.0;
    var denY = 0.0;

    for (var i = 0; i < n; i++) {
      final dx = x[i] - meanX;
      final dy = y[i] - meanY;
      num += dx * dy;
      denX += dx * dx;
      denY += dy * dy;
    }

    final den = math.sqrt(denX * denY);
    if (den == 0.0) throw const FormulaError('#DIV/0!');
    return num / den;
  }

  static double covariance(List<double> x, List<double> y,
      {bool sample = true}) {
    if (x.length != y.length || x.isEmpty) throw const FormulaError('#VALUE!');
    final n = x.length;
    final denom = sample ? n - 1 : n;
    if (denom <= 0) throw const FormulaError('#DIV/0!');

    final meanX = x.reduce((a, b) => a + b) / n;
    final meanY = y.reduce((a, b) => a + b) / n;

    var sum = 0.0;
    for (var i = 0; i < n; i++) {
      sum += (x[i] - meanX) * (y[i] - meanY);
    }
    return sum / denom;
  }

  static double mode(List<double> ns) {
    if (ns.isEmpty) throw const FormulaError('#N/A');
    final counts = <double, int>{};
    for (final v in ns) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    var maxCount = 0;
    double? modeVal;
    for (final entry in counts.entries) {
      if (entry.value > maxCount) {
        maxCount = entry.value;
        modeVal = entry.key;
      }
    }
    if (maxCount <= 1) throw const FormulaError('#N/A');
    return modeVal!;
  }

  static double geomean(List<double> ns) {
    if (ns.isEmpty) throw const FormulaError('#NUM!');
    var logSum = 0.0;
    for (final v in ns) {
      if (v <= 0.0) throw const FormulaError('#NUM!');
      logSum += math.log(v);
    }
    return math.exp(logSum / ns.length);
  }

  static double harmean(List<double> ns) {
    if (ns.isEmpty) throw const FormulaError('#NUM!');
    var invSum = 0.0;
    for (final v in ns) {
      if (v <= 0.0) throw const FormulaError('#NUM!');
      invSum += 1.0 / v;
    }
    if (invSum == 0.0) throw const FormulaError('#DIV/0!');
    return ns.length / invSum;
  }
}

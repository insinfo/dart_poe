// Pure Dart Financial Functions for Formula Evaluator
library;

import 'dart:math' as math;
import '../eval_value.dart';

class FinancialFunctions {
  FinancialFunctions._();

  static double pmt(double rate, double nper, double pv,
      [double fv = 0.0, int type = 0]) {
    if (nper == 0.0) throw const FormulaError('#DIV/0!');
    if (rate == 0.0) {
      return -(pv + fv) / nper;
    }
    final pvif = math.pow(1.0 + rate, nper).toDouble();
    return -rate * (pv * pvif + fv) / ((1.0 + rate * type) * (pvif - 1.0));
  }

  static double fv(double rate, double nper, double pmt,
      [double pv = 0.0, int type = 0]) {
    if (rate == 0.0) {
      return -(pv + pmt * nper);
    }
    final pvif = math.pow(1.0 + rate, nper).toDouble();
    return -pv * pvif - pmt * (1.0 + rate * type) * (pvif - 1.0) / rate;
  }

  static double pv(double rate, double nper, double pmt,
      [double fv = 0.0, int type = 0]) {
    if (rate == 0.0) {
      return -(fv + pmt * nper);
    }
    final pvif = math.pow(1.0 + rate, nper).toDouble();
    return (-fv - pmt * (1.0 + rate * type) * (pvif - 1.0) / rate) / pvif;
  }

  static double nper(double rate, double pmt, double pv,
      [double fv = 0.0, int type = 0]) {
    if (rate == 0.0) {
      if (pmt == 0.0) throw const FormulaError('#DIV/0!');
      return -(pv + fv) / pmt;
    }
    final z = pmt * (1.0 + rate * type) / rate;
    final num = -fv + z;
    final den = pv + z;
    if (num / den <= 0) throw const FormulaError('#NUM!');
    return math.log(num / den) / math.log(1.0 + rate);
  }

  static double npv(double rate, List<double> values) {
    if (rate <= -1.0) throw const FormulaError('#NUM!');
    var sum = 0.0;
    for (var i = 0; i < values.length; i++) {
      sum += values[i] / math.pow(1.0 + rate, i + 1);
    }
    return sum;
  }

  static double irr(List<double> values, [double guess = 0.1]) {
    if (values.isEmpty) throw const FormulaError('#NUM!');
    var r = guess;
    for (var iter = 0; iter < 100; iter++) {
      var f = 0.0;
      var df = 0.0;
      for (var i = 0; i < values.length; i++) {
        final v = values[i];
        final factor = math.pow(1.0 + r, i);
        f += v / factor;
        df -= i * v / (factor * (1.0 + r));
      }
      if (df == 0.0) break;
      final nextR = r - f / df;
      if ((nextR - r).abs() < 1e-9) {
        return nextR;
      }
      r = nextR;
    }
    return r;
  }

  static double rate(double nper, double pmt, double pv,
      [double fv = 0.0, int type = 0, double guess = 0.1]) {
    var r = guess;
    for (var iter = 0; iter < 100; iter++) {
      if (r <= -1.0) r = -0.999999;
      final pvif = math.pow(1.0 + r, nper).toDouble();
      final f = (r == 0.0)
          ? pv + pmt * nper + fv
          : pv * pvif + pmt * (1.0 + r * type) * (pvif - 1.0) / r + fv;
      final r2 = r + 1e-6;
      final pvif2 = math.pow(1.0 + r2, nper).toDouble();
      final f2 = (r2 == 0.0)
          ? pv + pmt * nper + fv
          : pv * pvif2 + pmt * (1.0 + r2 * type) * (pvif2 - 1.0) / r2 + fv;
      final df = (f2 - f) / 1e-6;
      if (df == 0.0) break;
      final nextR = r - f / df;
      if ((nextR - r).abs() < 1e-9) {
        return nextR;
      }
      r = nextR;
    }
    return r;
  }
}

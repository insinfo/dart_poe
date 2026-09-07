// Pure Dart Matrix & Subtotal Functions for Formula Evaluator
library;

import '../eval_value.dart';
import 'statistical.dart';

class MatrixFunctions {
  MatrixFunctions._();

  static RangeVal mmult(RangeVal a, RangeVal b) {
    if (a.rows.isEmpty || b.rows.isEmpty) throw const FormulaError('#VALUE!');
    final m = a.rows.length;
    final k = a.rows[0].length;
    final k2 = b.rows.length;
    final n = b.rows[0].length;

    if (k != k2) throw const FormulaError('#VALUE!');

    final result = <List<EvalValue>>[];
    for (var r = 0; r < m; r++) {
      final row = <EvalValue>[];
      for (var c = 0; c < n; c++) {
        var sum = 0.0;
        for (var p = 0; p < k; p++) {
          final vA = a.rows[r][p];
          final vB = b.rows[p][c];
          final nA = vA is NumVal ? vA.value : 0.0;
          final nB = vB is NumVal ? vB.value : 0.0;
          sum += nA * nB;
        }
        row.add(NumVal(sum));
      }
      result.add(row);
    }
    return RangeVal(result);
  }

  static RangeVal transpose(RangeVal a) {
    if (a.rows.isEmpty) return a;
    final m = a.rows.length;
    final n = a.rows[0].length;

    final result = <List<EvalValue>>[];
    for (var c = 0; c < n; c++) {
      final row = <EvalValue>[];
      for (var r = 0; r < m; r++) {
        row.add(a.rows[r][c]);
      }
      result.add(row);
    }
    return RangeVal(result);
  }

  static double mdeterm(RangeVal a) {
    final n = a.rows.length;
    if (n == 0 || a.rows[0].length != n) throw const FormulaError('#VALUE!');

    // Cópia da matriz com valores numéricos
    final m = List.generate(
      n,
      (r) => List.generate(n, (c) {
        final v = a.rows[r][c];
        return v is NumVal ? v.value : 0.0;
      }),
    );

    var det = 1.0;
    for (var i = 0; i < n; i++) {
      // Pivoteamento parcial
      var pivotRow = i;
      for (var j = i + 1; j < n; j++) {
        if (m[j][i].abs() > m[pivotRow][i].abs()) {
          pivotRow = j;
        }
      }

      if (pivotRow != i) {
        final temp = m[i];
        m[i] = m[pivotRow];
        m[pivotRow] = temp;
        det = -det;
      }

      final pivot = m[i][i];
      if (pivot == 0.0) return 0.0;
      det *= pivot;

      for (var j = i + 1; j < n; j++) {
        final factor = m[j][i] / pivot;
        for (var k = i + 1; k < n; k++) {
          m[j][k] -= factor * m[i][k];
        }
      }
    }

    return det;
  }

  static double subtotal(int code, List<double> numbers) {
    final fn = code > 100 ? code - 100 : code;
    switch (fn) {
      case 1: // AVERAGE
        if (numbers.isEmpty) throw const FormulaError('#DIV/0!');
        return numbers.reduce((a, b) => a + b) / numbers.length;
      case 2: // COUNT
        return numbers.length.toDouble();
      case 3: // COUNTA
        return numbers.length.toDouble();
      case 4: // MAX
        if (numbers.isEmpty) return 0.0;
        return numbers.reduce((a, b) => a > b ? a : b);
      case 5: // MIN
        if (numbers.isEmpty) return 0.0;
        return numbers.reduce((a, b) => a < b ? a : b);
      case 6: // PRODUCT
        return numbers.fold(1.0, (a, b) => a * b);
      case 7: // STDEV
        return StatisticalFunctions.stdev(numbers, sample: true);
      case 8: // STDEVP
        return StatisticalFunctions.stdev(numbers, sample: false);
      case 9: // SUM
        return numbers.fold(0.0, (a, b) => a + b);
      case 10: // VAR
        return StatisticalFunctions.variance(numbers, sample: true);
      case 11: // VARP
        return StatisticalFunctions.variance(numbers, sample: false);
      default:
        throw const FormulaError('#VALUE!');
    }
  }
}

// Pure Dart Modern Dynamic Array Functions for Formula Evaluator
library;

import '../eval_value.dart';

class DynamicArrayFunctions {
  DynamicArrayFunctions._();

  static RangeVal sequence(int rows,
      [int columns = 1, double start = 1.0, double step = 1.0]) {
    if (rows < 1 || columns < 1) throw const FormulaError('#VALUE!');
    final result = <List<EvalValue>>[];
    var current = start;

    for (var r = 0; r < rows; r++) {
      final row = <EvalValue>[];
      for (var c = 0; c < columns; c++) {
        row.add(NumVal(current));
        current += step;
      }
      result.add(row);
    }
    return RangeVal(result);
  }

  static RangeVal unique(RangeVal array,
      {bool byCol = false, bool exactlyOnce = false}) {
    if (array.rows.isEmpty) return array;

    if (!byCol) {
      // Filtrar linhas
      final rowStrings = array.rows.map(_rowKey).toList();
      final counts = <String, int>{};
      for (final s in rowStrings) {
        counts[s] = (counts[s] ?? 0) + 1;
      }

      final seen = <String>{};
      final result = <List<EvalValue>>[];
      for (var i = 0; i < array.rows.length; i++) {
        final key = rowStrings[i];
        if (exactlyOnce) {
          if (counts[key] == 1) {
            result.add(array.rows[i]);
          }
        } else {
          if (seen.add(key)) {
            result.add(array.rows[i]);
          }
        }
      }
      if (result.isEmpty) throw const FormulaError('#CALC!');
      return RangeVal(result);
    } else {
      // Filtrar colunas
      final numCols = array.rows[0].length;
      final colStrings = List.generate(
        numCols,
        (c) => array.rows.map((r) => _valKey(r[c])).join('|'),
      );
      final counts = <String, int>{};
      for (final s in colStrings) {
        counts[s] = (counts[s] ?? 0) + 1;
      }

      final selectedCols = <int>[];
      final seen = <String>{};
      for (var c = 0; c < numCols; c++) {
        final key = colStrings[c];
        if (exactlyOnce) {
          if (counts[key] == 1) selectedCols.add(c);
        } else {
          if (seen.add(key)) selectedCols.add(c);
        }
      }
      if (selectedCols.isEmpty) throw const FormulaError('#CALC!');

      final result = <List<EvalValue>>[];
      for (var r = 0; r < array.rows.length; r++) {
        result.add(selectedCols.map((c) => array.rows[r][c]).toList());
      }
      return RangeVal(result);
    }
  }

  static RangeVal sort(RangeVal array,
      {int sortIndex = 1, int sortOrder = 1, bool byCol = false}) {
    if (array.rows.isEmpty) return array;

    if (!byCol) {
      final colIdx = sortIndex - 1;
      if (colIdx < 0 || colIdx >= array.rows[0].length) {
        throw const FormulaError('#VALUE!');
      }

      final sortedRows = List<List<EvalValue>>.from(array.rows);
      sortedRows.sort((rowA, rowB) {
        final cmp = _compareVals(rowA[colIdx], rowB[colIdx]);
        return sortOrder >= 0 ? cmp : -cmp;
      });
      return RangeVal(sortedRows);
    } else {
      final rowIdx = sortIndex - 1;
      if (rowIdx < 0 || rowIdx >= array.rows.length) {
        throw const FormulaError('#VALUE!');
      }

      final numCols = array.rows[0].length;
      final colIndices = List<int>.generate(numCols, (i) => i);
      colIndices.sort((a, b) {
        final cmp = _compareVals(array.rows[rowIdx][a], array.rows[rowIdx][b]);
        return sortOrder >= 0 ? cmp : -cmp;
      });

      final result = <List<EvalValue>>[];
      for (var r = 0; r < array.rows.length; r++) {
        result.add(colIndices.map((c) => array.rows[r][c]).toList());
      }
      return RangeVal(result);
    }
  }

  static RangeVal filter(RangeVal array, RangeVal include,
      [EvalValue? ifEmpty]) {
    if (array.rows.length != include.rows.length) {
      throw const FormulaError('#VALUE!');
    }

    final filtered = <List<EvalValue>>[];
    for (var r = 0; r < array.rows.length; r++) {
      final inc = include.rows[r][0];
      final isIncluded = (inc is BoolVal && inc.value) ||
          (inc is NumVal && inc.value != 0);
      if (isIncluded) {
        filtered.add(array.rows[r]);
      }
    }

    if (filtered.isEmpty) {
      if (ifEmpty != null) return RangeVal([[ifEmpty]]);
      throw const FormulaError('#CALC!');
    }
    return RangeVal(filtered);
  }

  static int xmatch(EvalValue lookupVal, RangeVal lookupArray,
      {int matchMode = 0, int searchMode = 1}) {
    final flat = <EvalValue>[];
    for (final row in lookupArray.rows) {
      flat.addAll(row);
    }
    if (flat.isEmpty) throw const FormulaError('#N/A');

    final indices = searchMode >= 0
        ? List<int>.generate(flat.length, (i) => i)
        : List<int>.generate(flat.length, (i) => flat.length - 1 - i);

    for (final idx in indices) {
      final item = flat[idx];
      final cmp = _compareVals(item, lookupVal);
      if (matchMode == 0) {
        // Exato
        if (cmp == 0) return idx + 1;
      } else if (matchMode == -1) {
        // Exato ou menor
        if (cmp <= 0) return idx + 1;
      } else if (matchMode == 1) {
        // Exato ou maior
        if (cmp >= 0) return idx + 1;
      }
    }

    throw const FormulaError('#N/A');
  }

  static String _rowKey(List<EvalValue> row) =>
      row.map(_valKey).join('|');

  static String _valKey(EvalValue v) => switch (v) {
        NumVal(:final value) => 'N:$value',
        StrVal(:final value) => 'S:$value',
        BoolVal(:final value) => 'B:$value',
        BlankVal() => 'BLANK',
        ErrVal(:final code) => 'E:$code',
        RangeVal() => 'RANGE',
      };

  static int _compareVals(EvalValue a, EvalValue b) {
    if (a is NumVal && b is NumVal) {
      return a.value.compareTo(b.value);
    }
    if (a is StrVal && b is StrVal) {
      return a.value.toLowerCase().compareTo(b.value.toLowerCase());
    }
    if (a is BoolVal && b is BoolVal) {
      if (a.value == b.value) return 0;
      return a.value ? 1 : -1;
    }
    return _valKey(a).compareTo(_valKey(b));
  }
}

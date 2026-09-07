// port of org.apache.poi.xssf.usermodel.XSSFFormulaEvaluator (subconjunto MVP)
//
// Avalia formulas do workbook sob demanda, resolvendo referencias de celula
// (inclusive formulas dependentes) com memoizacao e deteccao de ciclo.
library;

import '../../ss/formula/eval_value.dart';
import '../../ss/formula/evaluator.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart' as uv;
import '../../ss/usermodel/date_util.dart';
import 'xssf_cell.dart';
import 'xssf_table.dart';
import 'xssf_workbook.dart';

class XSSFFormulaEvaluator implements FormulaContext {
  final XSSFWorkbook workbook;
  String _currentSheet;
  int? _currentRow;
  int? _currentCol;

  int? get currentRow => _currentRow;
  int? get currentCol => _currentCol;

  final Map<String, EvalValue> _cache = {};
  final Set<String> _visiting = {};

  XSSFFormulaEvaluator(this.workbook)
      : _currentSheet =
            workbook.numberOfSheets > 0 ? workbook.getSheetAt(0).sheetName : '';

  /// Avalia a celula (deve ser formula) e retorna seu valor como CellValue.
  uv.CellValue evaluate(XSSFCell cell) {
    _currentSheet = cell.row.sheet.sheetName;
    _currentRow = cell.row.rowNum;
    _currentCol = cell.columnIndex;
    final formula = cell.cellFormula;
    if (formula == null) return cell.value;
    final ev = FormulaEvaluator(this);
    final result = ev.evaluateString(formula);
    return _toCellValue(result);
  }

  /// Avalia uma string de formula diretamente no contexto de uma celula ou planilha
  EvalValue evaluateFormula(String formula, {int? row, int? col, String? sheet}) {
    if (sheet != null) _currentSheet = sheet;
    _currentRow = row;
    _currentCol = col;
    final ev = FormulaEvaluator(this);
    return ev.evaluateString(formula);
  }

  /// Avalia a formula e grava o valor em cache na celula (setCellValue),
  /// preservando a formula. Retorna o tipo do resultado.
  void evaluateInCell(XSSFCell cell) {
    if (cell.cellFormula == null) return;
    final formula = cell.cellFormula!;
    final v = evaluate(cell);
    // mantem a formula, atualiza o cache
    cell.loadFormula(formula, v);
  }

  /// Avalia todas as celulas-formula do workbook, gravando o cache.
  void evaluateAll() {
    for (final sheet in workbook.sheets) {
      for (final row in sheet.rows) {
        for (final cell in row.cells) {
          if (cell.cellType == CellType.formula) {
            evaluateInCell(cell);
          }
        }
      }
    }
  }

  // ---- FormulaContext ----

  @override
  EvalValue resolveCell(String? sheet, int row, int col) {
    final sheetName = sheet ?? _currentSheet;
    final key = '$sheetName!$row:$col';
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_visiting.contains(key)) {
      return const ErrVal('#REF!'); // ciclo
    }

    final xsheet = workbook.getSheet(sheetName);
    final cell = xsheet?.getRow(row)?.getCell(col);
    if (cell == null) return const BlankVal();

    EvalValue result;
    if (cell.cellType == CellType.formula) {
      _visiting.add(key);
      final prev = _currentSheet;
      _currentSheet = sheetName;
      final ev = FormulaEvaluator(this);
      result = ev.evaluateString(cell.cellFormula!);
      _currentSheet = prev;
      _visiting.remove(key);
    } else {
      result = _scalarOf(cell);
    }
    _cache[key] = result;
    return result;
  }

  @override
  EvalValue resolveStructuredReference(
    String? tableName,
    String column, {
    bool isThisRow = false,
    String? specialSection,
  }) {
    // 1. Encontrar a tabela alvo
    XSSFTable? table;
    if (tableName != null) {
      final uName = tableName.toUpperCase();
      for (final s in workbook.sheets) {
        for (final t in s.tables) {
          if (t.name.toUpperCase() == uName || t.displayName.toUpperCase() == uName) {
            table = t;
            break;
          }
        }
        if (table != null) break;
      }
    } else {
      final curSheet = workbook.getSheet(_currentSheet);
      if (curSheet != null) {
        if (_currentRow != null) {
          for (final t in curSheet.tables) {
            if (_currentRow! >= t.startRow && _currentRow! <= t.endRow) {
              table = t;
              break;
            }
          }
        }
        table ??= curSheet.tables.firstOrNull;
      }
    }

    if (table == null) return const ErrVal('#NAME?');

    // 2. Encontrar coluna
    var colIdx = -1;
    if (column.isNotEmpty) {
      colIdx = table.findColumnIndex(column);
      if (colIdx == -1) return const ErrVal('#NAME?');
    }

    final sheetName = table.sheet.sheetName;
    final sheetCol = colIdx != -1 ? table.startCol + colIdx : table.startCol;

    // 3. Linha corrente (@)
    if (isThisRow) {
      if (_currentRow == null || colIdx == -1) return const ErrVal('#VALUE!');
      return resolveCell(sheetName, _currentRow!, sheetCol);
    }

    // 4. Seções especiais (#Headers, #Totals, #All, #Data)
    final sec = specialSection?.toUpperCase();
    if (sec == '#HEADERS') {
      if (table.headerRowCount == 0) return const ErrVal('#REF!');
      if (colIdx != -1) {
        return resolveCell(sheetName, table.startRow, sheetCol);
      }
      final headerRow = <EvalValue>[];
      for (var c = table.startCol; c <= table.endCol; c++) {
        headerRow.add(resolveCell(sheetName, table.startRow, c));
      }
      return RangeVal([headerRow]);
    }

    if (sec == '#TOTALS') {
      if (table.totalsRowCount == 0) return const ErrVal('#REF!');
      final totRow = table.endRow;
      if (colIdx != -1) {
        return resolveCell(sheetName, totRow, sheetCol);
      }
      final totalsRow = <EvalValue>[];
      for (var c = table.startCol; c <= table.endCol; c++) {
        totalsRow.add(resolveCell(sheetName, totRow, c));
      }
      return RangeVal([totalsRow]);
    }

    int startR = table.startRow + table.headerRowCount;
    int endR = table.endRow - table.totalsRowCount;

    if (sec == '#ALL') {
      startR = table.startRow;
      endR = table.endRow;
    }

    if (startR > endR) return const ErrVal('#REF!');

    final rows = <List<EvalValue>>[];
    for (var r = startR; r <= endR; r++) {
      if (colIdx != -1) {
        rows.add([resolveCell(sheetName, r, sheetCol)]);
      } else {
        final rowVals = <EvalValue>[];
        for (var c = table.startCol; c <= table.endCol; c++) {
          rowVals.add(resolveCell(sheetName, r, c));
        }
        rows.add(rowVals);
      }
    }
    return RangeVal(rows);
  }

  EvalValue _scalarOf(XSSFCell cell) {
    switch (cell.value) {
      case uv.NumberValue(:final value):
        return NumVal(value);
      case uv.DateValue(:final value):
        return NumVal(DateUtil.getExcelDate(value));
      case uv.TextValue(:final value):
        return StrVal(value);
      case uv.BoolValue(:final value):
        return BoolVal(value);
      case uv.ErrorValue(:final code):
        return ErrVal(code);
      case uv.BlankValue():
        return const BlankVal();
      default:
        return const BlankVal();
    }
  }

  uv.CellValue _toCellValue(EvalValue v) {
    switch (v) {
      case NumVal(:final value):
        return uv.NumberValue(value);
      case StrVal(:final value):
        return uv.TextValue(value);
      case BoolVal(:final value):
        return uv.BoolValue(value);
      case ErrVal(:final code):
        return uv.ErrorValue(code);
      case BlankVal():
        return const uv.BlankValue();
      case RangeVal():
        // resultado de intervalo: usa a primeira celula (comportamento simples)
        final rows = v.rows;
        if (rows.isNotEmpty && rows[0].isNotEmpty) {
          return _toCellValue(rows[0][0]);
        }
        return const uv.BlankValue();
    }
  }
}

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
import 'xssf_workbook.dart';

class XSSFFormulaEvaluator implements FormulaContext {
  final XSSFWorkbook workbook;
  String _currentSheet;

  final Map<String, EvalValue> _cache = {};
  final Set<String> _visiting = {};

  XSSFFormulaEvaluator(this.workbook)
      : _currentSheet =
            workbook.numberOfSheets > 0 ? workbook.getSheetAt(0).sheetName : '';

  /// Avalia a celula (deve ser formula) e retorna seu valor como CellValue.
  uv.CellValue evaluate(XSSFCell cell) {
    _currentSheet = cell.row.sheet.sheetName;
    final formula = cell.cellFormula;
    if (formula == null) return cell.value;
    final ev = FormulaEvaluator(this);
    final result = ev.evaluateString(formula);
    return _toCellValue(result);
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

// Port of org.apache.poi.hssf.usermodel.HSSFCell
library;

import '../../ss/usermodel/cell.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/comment.dart';
import '../../ss/usermodel/date_util.dart';
import '../../ss/usermodel/hyperlink.dart';
import 'hssf_hyperlink.dart';
import 'hssf_row.dart';

class HSSFCell implements Cell {
  final HSSFRow row;
  final int _col;

  CellType _type = CellType.blank;
  double _num = 0;
  String _text = '';
  bool _bool = false;
  String? _formula;
  CellValue? _cachedFormulaValue;
  CellStyle? _style;
  Comment? _comment;

  HSSFCell(this.row, this._col);

  @override
  int get rowIndex => row.rowNum;
  @override
  int get columnIndex => _col;
  @override
  CellType get cellType => _type;

  @override
  Comment? get cellComment => _comment;

  @override
  set cellComment(Comment? comment) => _comment = comment;

  @override
  Hyperlink? get hyperlink =>
      row.sheet.getHyperlink(rowIndex, columnIndex);

  @override
  set hyperlink(Hyperlink? link) {
    if (link == null) {
      row.sheet.removeHyperlink(rowIndex, columnIndex);
      return;
    }
    link.firstRow = rowIndex;
    link.lastRow = rowIndex;
    link.firstColumn = columnIndex;
    link.lastColumn = columnIndex;
    if (link is HSSFHyperlink) {
      row.sheet.setHyperlink(link);
    } else {
      final hl = HSSFHyperlink(link.type)
        ..firstRow = rowIndex
        ..lastRow = rowIndex
        ..firstColumn = columnIndex
        ..lastColumn = columnIndex
        ..address = link.address
        ..label = link.label;
      row.sheet.setHyperlink(hl);
    }
  }

  @override
  CellStyle? get cellStyle => _style;

  @override
  set cellStyle(CellStyle? style) => _style = style;

  @override
  void setCellValue(Object? v) {
    switch (v) {
      case null:
        _type = CellType.blank;
        _num = 0;
        _text = '';
        _bool = false;
      case num():
        _type = CellType.numeric;
        _num = v.toDouble();
      case bool():
        _type = CellType.boolean;
        _bool = v;
      case DateTime():
        _type = CellType.numeric;
        _num = DateUtil.getExcelDate(v);
      case String():
        _type = CellType.string;
        _text = v;
      case CellValue():
        switch (v) {
          case NumberValue(:final value):
            setCellValue(value);
          case TextValue(:final value):
            setCellValue(value);
          case BoolValue(:final value):
            setCellValue(value);
          case DateValue(:final value):
            setCellValue(value);
          case BlankValue():
            setCellValue(null);
          case ErrorValue():
            _type = CellType.error;
          case FormulaValue(:final formula, :final cached):
            cellFormula = formula;
            _cachedFormulaValue = cached;
        }
      default:
        _type = CellType.string;
        _text = v.toString();
    }
  }

  @override
  double get numericCellValue {
    final cached = _cachedFormulaValue;
    if (_type == CellType.formula && cached is NumberValue) return cached.value;
    return _num;
  }

  @override
  String get stringCellValue => _text;

  @override
  bool get booleanCellValue => _bool;

  @override
  DateTime? get dateCellValue =>
      _type == CellType.numeric ? DateUtil.getJavaDate(_num) : null;

  @override
  String? get cellFormula => _formula;

  @override
  set cellFormula(String? formula) {
    if (formula == null) {
      _formula = null;
      _cachedFormulaValue = null;
    } else {
      _type = CellType.formula;
      _formula = formula.startsWith('=') ? formula.substring(1) : formula;
    }
  }

  @override
  void setCellFormula(String? formula) => cellFormula = formula;

  @override
  CellValue get value => switch (_type) {
        CellType.blank => const BlankValue(),
        CellType.numeric => NumberValue(_num),
        CellType.string => TextValue(_text),
        CellType.boolean => BoolValue(_bool),
        CellType.error => const ErrorValue('#VALUE!'),
        CellType.formula => FormulaValue(_formula ?? '', cached: _cachedFormulaValue ?? NumberValue(_num)),
      };
}

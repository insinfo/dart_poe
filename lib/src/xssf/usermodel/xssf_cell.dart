// port of org.apache.poi.xssf.usermodel.XSSFCell (subconjunto MVP)
library;

import '../../ss/usermodel/cell.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/comment.dart';
import '../../ss/usermodel/date_util.dart';
import '../../ss/usermodel/hyperlink.dart';
import '../../ss/util/cell_address.dart';
import 'xssf_cell_style.dart';
import 'xssf_hyperlink.dart';
import 'xssf_row.dart';

class XSSFCell implements Cell {
  final XSSFRow row;
  final int _col;

  CellType _type = CellType.blank;
  double _num = 0;
  String _text = '';
  int? _sstIndex;
  bool _bool = false;
  String? _formula;
  CellValue? _cached;
  String _errorCode = '';
  int _styleIndex = 0;
  bool _dateHint = false;

  XSSFCell(this.row, this._col);

  @override
  int get rowIndex => row.rowNum;
  @override
  int get columnIndex => _col;
  @override
  CellType get cellType => _type;

  int get styleIndex => _styleIndex;
  int? get sharedStringIndex => _sstIndex;

  @override
  Comment? get cellComment =>
      row.sheet.getCellComment(CellAddress(rowIndex, columnIndex));

  @override
  set cellComment(Comment? comment) {
    final addr = CellAddress(rowIndex, columnIndex);
    if (comment == null) {
      row.sheet.removeCellComment(addr);
      return;
    }
    comment.address = addr;
    row.sheet.setCellComment(addr, comment);
  }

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
    if (link is XSSFHyperlink) {
      row.sheet.setHyperlink(link);
    } else {
      final xl = XSSFHyperlink(link.type,
          address: link.address, label: link.label)
        ..firstRow = rowIndex
        ..lastRow = rowIndex
        ..firstColumn = columnIndex
        ..lastColumn = columnIndex;
      row.sheet.setHyperlink(xl);
    }
  }

  // ---- API de escrita (usuario) ----

  @override
  void setCellValue(Object? v) {
    switch (v) {
      case null:
        _type = CellType.blank;
      case num n:
        _type = CellType.numeric;
        _num = n.toDouble();
        _dateHint = false;
      case bool b:
        _type = CellType.boolean;
        _bool = b;
      case DateTime dt:
        _type = CellType.numeric;
        _num = DateUtil.getExcelDate(dt.isUtc ? dt : dt.toUtc());
        _dateHint = true;
        _applyDefaultDateStyleIfNeeded();
      case String s:
        _setString(s);
      case NumberValue nv:
        setCellValue(nv.value);
      case TextValue tv:
        _setString(tv.value);
      case BoolValue bv:
        setCellValue(bv.value);
      case DateValue dv:
        setCellValue(dv.value);
      case ErrorValue ev:
        _type = CellType.error;
        _errorCode = ev.code;
      case FormulaValue fv:
        cellFormula = fv.formula;
        _cached = fv.cached;
      case BlankValue():
        _type = CellType.blank;
      default:
        throw ArgumentError('Tipo de valor nao suportado: ${v.runtimeType}');
    }
  }

  void _setString(String s) {
    _type = CellType.string;
    _text = s;
    _sstIndex = row.sheet.workbook.sharedStrings.addString(s);
  }

  void _applyDefaultDateStyleIfNeeded() {
    if (_styleIndex == 0) {
      cellStyle = row.sheet.workbook.defaultDateStyle;
    }
  }

  @override
  String? get cellFormula => _type == CellType.formula ? _formula : null;
  @override
  set cellFormula(String? formula) {
    if (formula == null) {
      if (_type == CellType.formula) _type = CellType.blank;
      _formula = null;
      return;
    }
    _type = CellType.formula;
    _formula = formula.startsWith('=') ? formula.substring(1) : formula;
  }

  @override
  void setCellFormula(String? formula) => cellFormula = formula;

  // ---- API de leitura ----

  @override
  double get numericCellValue {
    if (_type == CellType.numeric) return _num;
    if (_type == CellType.formula && _cached is NumberValue) {
      return (_cached as NumberValue).value;
    }
    throw StateError('Celula nao e numerica (tipo $_type)');
  }

  @override
  String get stringCellValue {
    if (_type == CellType.string) return _text;
    if (_type == CellType.formula && _cached is TextValue) {
      return (_cached as TextValue).value;
    }
    return _text;
  }

  @override
  bool get booleanCellValue {
    if (_type == CellType.boolean) return _bool;
    if (_type == CellType.formula && _cached is BoolValue) {
      return (_cached as BoolValue).value;
    }
    throw StateError('Celula nao e booleana (tipo $_type)');
  }

  @override
  DateTime? get dateCellValue {
    if (_type != CellType.numeric) return null;
    return DateUtil.getJavaDate(_num);
  }

  bool get isDateFormatted {
    if (_type != CellType.numeric) return false;
    if (_dateHint) return true;
    final style = cellStyle;
    if (style == null) return false;
    return DateUtil.isADateFormat(style.dataFormat, style.dataFormatString);
  }

  @override
  CellValue get value {
    switch (_type) {
      case CellType.blank:
        return const BlankValue();
      case CellType.numeric:
        return isDateFormatted
            ? DateValue(DateUtil.getJavaDate(_num)!)
            : NumberValue(_num);
      case CellType.string:
        return TextValue(_text);
      case CellType.boolean:
        return BoolValue(_bool);
      case CellType.error:
        return ErrorValue(_errorCode);
      case CellType.formula:
        return FormulaValue(_formula ?? '', cached: _cached);
    }
  }

  @override
  CellStyle? get cellStyle =>
      XSSFCellStyle(row.sheet.workbook.stylesTable, _styleIndex);
  @override
  set cellStyle(CellStyle? style) => _styleIndex = style?.index ?? 0;

  // ---- carga a partir do XML (usado por XSSFSheet) ----

  void loadNumeric(double v) {
    _type = CellType.numeric;
    _num = v;
  }

  void loadSharedString(int index, String resolved) {
    _type = CellType.string;
    _sstIndex = index;
    _text = resolved;
  }

  void loadInlineOrStr(String text) {
    _type = CellType.string;
    _text = text;
  }

  void loadBoolean(bool v) {
    _type = CellType.boolean;
    _bool = v;
  }

  void loadError(String code) {
    _type = CellType.error;
    _errorCode = code;
  }

  void loadFormula(String formula, CellValue? cached) {
    _type = CellType.formula;
    _formula = formula;
    _cached = cached;
  }

  void loadStyleIndex(int idx) => _styleIndex = idx;
}

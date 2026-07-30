// port of org.apache.poi.xssf.streaming.SXSSFCell (subconjunto MVP)
//
// Celula leve do caminho de streaming. Serializa-se direto como texto XML
// (<c>...</c>) sem construir DOM — custo O(1) por celula.
library;

import '../../common/util/xml_number.dart';
import '../../common/xml/serializer.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/date_util.dart';
import '../../ss/util/cell_reference.dart';
import 'sxssf_row.dart';

class SXSSFCell {
  final SXSSFRow row;
  final int columnIndex;

  CellType type = CellType.blank;
  double _num = 0;
  bool _bool = false;
  int? _sstIndex;
  String? _formula;
  String? _errorCode;
  int styleIndex = 0;

  SXSSFCell(this.row, this.columnIndex);

  int get rowIndex => row.rowNum;

  /// Define o valor a partir de num, String, bool, DateTime, CellValue ou null.
  void setCellValue(Object? v) {
    switch (v) {
      case null:
        type = CellType.blank;
      case num n:
        setNumeric(n.toDouble());
      case bool b:
        setBoolean(b);
      case DateTime dt:
        setNumeric(DateUtil.getExcelDate(dt.isUtc ? dt : dt.toUtc()));
        if (styleIndex == 0) styleIndex = row.sheet.workbook.defaultDateStyleIndex;
      case String s:
        setSharedString(row.sheet.workbook.sharedStrings.addString(s));
      case NumberValue(:final value):
        setNumeric(value);
      case TextValue(:final value):
        setSharedString(row.sheet.workbook.sharedStrings.addString(value));
      case BoolValue(:final value):
        setBoolean(value);
      case DateValue(:final value):
        setCellValue(value);
      case ErrorValue(:final code):
        setError(code);
      case FormulaValue(:final formula, :final cached):
        final cachedNum = cached is NumberValue ? cached.value : null;
        setFormula(formula, cachedNumeric: cachedNum);
      case BlankValue():
        type = CellType.blank;
      default:
        throw ArgumentError('Tipo de valor nao suportado: ${v.runtimeType}');
    }
  }

  void setNumeric(double v) {
    type = CellType.numeric;
    _num = v;
  }

  void setBoolean(bool v) {
    type = CellType.boolean;
    _bool = v;
  }

  /// Define string ja indexada na shared strings table.
  void setSharedString(int index) {
    type = CellType.string;
    _sstIndex = index;
  }

  void setFormula(String formula, {double? cachedNumeric}) {
    type = CellType.formula;
    _formula = formula.startsWith('=') ? formula.substring(1) : formula;
    if (cachedNumeric != null) _num = cachedNumeric;
  }

  void setError(String code) {
    type = CellType.error;
    _errorCode = code;
  }

  // Cache de nomes de coluna (A, B, ..., AA, ...) — evita realocar CellReference
  // por celula no caminho quente de streaming.
  static final List<String> _colNames = [];
  static String _colName(int c) {
    while (_colNames.length <= c) {
      _colNames.add(CellReference.convertNumToColString(_colNames.length));
    }
    return _colNames[c];
  }

  /// Serializa esta celula como <c>...</c> no [buffer].
  void writeTo(StringBuffer buffer) {
    buffer
      ..write('<c r="')
      ..write(_colName(columnIndex))
      ..write(rowIndex + 1)
      ..write('"');
    if (styleIndex != 0) buffer..write(' s="')..write(styleIndex)..write('"');

    switch (type) {
      case CellType.blank:
        buffer.write('/>');
      case CellType.numeric:
        buffer..write('><v>')..write(xmlNum(_num))..write('</v></c>');
      case CellType.string:
        buffer..write(' t="s"><v>')..write(_sstIndex ?? 0)..write('</v></c>');
      case CellType.boolean:
        buffer..write(' t="b"><v>')..write(_bool ? '1' : '0')..write('</v></c>');
      case CellType.error:
        buffer
          ..write(' t="e"><v>')
          ..write(XmlEscape.text(_errorCode ?? '#VALUE!'))
          ..write('</v></c>');
      case CellType.formula:
        buffer
          ..write('><f>')
          ..write(XmlEscape.text(_formula ?? ''))
          ..write('</f>');
        if (_num != 0) buffer..write('<v>')..write(xmlNum(_num))..write('</v>');
        buffer.write('</c>');
    }
  }
}

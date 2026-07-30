// port of org.apache.poi.xssf.usermodel.XSSFRow (subconjunto MVP)
library;

import '../../ss/usermodel/row.dart';
import 'xssf_cell.dart';
import 'xssf_sheet.dart';

class XSSFRow implements Row {
  final XSSFSheet sheet;
  final int _rowNum;

  /// Celulas por coluna (esparso).
  final Map<int, XSSFCell> _cells = {};
  double? heightPts;

  XSSFRow(this.sheet, this._rowNum);

  @override
  int get rowNum => _rowNum;

  @override
  XSSFCell createCell(int column) =>
      _cells.putIfAbsent(column, () => XSSFCell(this, column));

  @override
  XSSFCell? getCell(int column) => _cells[column];

  @override
  Iterable<XSSFCell> get cells {
    final keys = _cells.keys.toList()..sort();
    return keys.map((k) => _cells[k]!);
  }

  @override
  int get firstCellNum {
    if (_cells.isEmpty) return -1;
    return _cells.keys.reduce((a, b) => a < b ? a : b);
  }

  @override
  int get lastCellNum {
    if (_cells.isEmpty) return -1;
    return _cells.keys.reduce((a, b) => a > b ? a : b) + 1;
  }

  @override
  double? get heightInPoints => heightPts;
  @override
  set heightInPoints(double? v) => heightPts = v;
}

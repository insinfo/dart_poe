// Port of org.apache.poi.hssf.usermodel.HSSFRow
library;

import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/row.dart';
import 'hssf_cell.dart';
import 'hssf_sheet.dart';

class HSSFRow implements Row {
  final HSSFSheet sheet;
  final int _rowNum;
  final Map<int, HSSFCell> _cells = {};
  double? _heightInPoints;

  HSSFRow(this.sheet, this._rowNum);

  @override
  int get rowNum => _rowNum;

  @override
  double? get heightInPoints => _heightInPoints;

  @override
  set heightInPoints(double? v) => _heightInPoints = v;

  @override
  HSSFCell createCell(int column, [CellType type = CellType.blank]) {
    final cell = HSSFCell(this, column);
    _cells[column] = cell;
    return cell;
  }

  @override
  HSSFCell? getCell(int column) => _cells[column];

  @override
  Iterable<HSSFCell> get cells {
    final keys = _cells.keys.toList()..sort();
    return keys.map((k) => _cells[k]!);
  }

  @override
  int get firstCellNum =>
      _cells.isEmpty ? -1 : _cells.keys.reduce((a, b) => a < b ? a : b);

  @override
  int get lastCellNum =>
      _cells.isEmpty ? -1 : _cells.keys.reduce((a, b) => a > b ? a : b) + 1;

  @override
  int get physicalNumberOfCells => _cells.length;
}

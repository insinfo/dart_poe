// Port of org.apache.poi.hssf.usermodel.HSSFSheet
library;

import '../../ss/usermodel/drawing.dart';
import '../../ss/usermodel/sheet.dart';
import '../../ss/util/cell_range_address.dart';
import 'hssf_row.dart';
import 'hssf_workbook.dart';

class HSSFSheet implements Sheet {
  final HSSFWorkbook workbook;
  @override
  final String sheetName;

  final Map<int, HSSFRow> _rows = {};
  final List<CellRangeAddress> _merges = [];

  HSSFSheet(this.workbook, this.sheetName);

  @override
  HSSFRow createRow(int rownum) =>
      _rows.putIfAbsent(rownum, () => HSSFRow(this, rownum));

  @override
  HSSFRow? getRow(int rownum) => _rows[rownum];

  @override
  Iterable<HSSFRow> get rows {
    final keys = _rows.keys.toList()..sort();
    return keys.map((k) => _rows[k]!);
  }

  @override
  int get firstRowNum =>
      _rows.isEmpty ? -1 : _rows.keys.reduce((a, b) => a < b ? a : b);

  @override
  int get lastRowNum =>
      _rows.isEmpty ? -1 : _rows.keys.reduce((a, b) => a > b ? a : b);

  @override
  int get physicalNumberOfRows => _rows.length;

  @override
  int addMergedRegion(CellRangeAddress region) {
    _merges.add(region);
    return _merges.length - 1;
  }

  @override
  List<CellRangeAddress> get mergedRegions => List.unmodifiable(_merges);

  @override
  void setColumnWidth(int columnIndex, double widthInChars) {}

  @override
  double? getColumnWidth(int columnIndex) => null;

  @override
  Drawing createDrawingPatriarch() {
    throw UnsupportedError('Desenhos em .xls (ddf/Escher) nao implementados nesta fatia');
  }
}

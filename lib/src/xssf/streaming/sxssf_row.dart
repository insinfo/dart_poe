// port of org.apache.poi.xssf.streaming.SXSSFRow (subconjunto MVP)
library;

import '../../common/util/xml_number.dart';
import 'sxssf_cell.dart';
import 'sxssf_sheet.dart';

class SXSSFRow {
  final SXSSFSheet sheet;
  final int rowNum;
  final Map<int, SXSSFCell> _cells = {};
  double? heightPts;

  SXSSFRow(this.sheet, this.rowNum);

  SXSSFCell createCell(int column) =>
      _cells.putIfAbsent(column, () => SXSSFCell(this, column));

  SXSSFCell? getCell(int column) => _cells[column];

  bool get isEmpty => _cells.isEmpty;

  int get minCol =>
      _cells.isEmpty ? -1 : _cells.keys.reduce((a, b) => a < b ? a : b);
  int get maxCol =>
      _cells.isEmpty ? -1 : _cells.keys.reduce((a, b) => a > b ? a : b);

  /// Serializa esta linha como <row>...</row> no [buffer].
  void writeTo(StringBuffer buffer) {
    buffer..write('<row r="')..write(rowNum + 1)..write('"');
    if (heightPts != null) {
      buffer
        ..write(' ht="')
        ..write(xmlNum(heightPts!))
        ..write('" customHeight="1"');
    }
    if (_cells.isEmpty) {
      buffer.write('/>');
      return;
    }
    buffer.write('>');
    final cols = _cells.keys.toList()..sort();
    for (final c in cols) {
      _cells[c]!.writeTo(buffer);
    }
    buffer.write('</row>');
  }
}

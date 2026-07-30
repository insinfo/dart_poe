// port of org.apache.poi.xssf.streaming.SXSSFSheet (subconjunto MVP)
//
// Planilha de streaming: mantem apenas uma janela das ultimas N linhas em
// memoria; linhas mais antigas sao descarregadas para um SheetDataWriter
// (TempStore). Ver docs/07-performance.md §7.2.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../ss/util/cell_range_address.dart';
import '../../ss/util/cell_reference.dart';
import '../../common/util/xml_number.dart';
import '../usermodel/xssf_relation.dart';
import 'sheet_data_writer.dart';
import 'sxssf_row.dart';
import 'sxssf_workbook.dart';

class SXSSFSheet {
  final SXSSFWorkbook workbook;
  final String sheetName;
  final String partName;

  /// Tamanho da janela de linhas vivas (-1 = ilimitado).
  final int rowAccessWindowSize;

  final Map<int, SXSSFRow> _window = {};
  SheetDataWriter? _writer;
  int _highestFlushedRow = -1;

  final List<CellRangeAddress> _merges = [];
  final Map<int, double> _colWidths = {};

  SXSSFSheet(this.workbook, this.sheetName, this.partName,
      this.rowAccessWindowSize);

  /// Cria uma linha nova. As linhas devem ser criadas em ordem crescente acima
  /// da marca de descarga (limitacao do streaming, como no POI).
  SXSSFRow createRow(int rownum) {
    if (rownum <= _highestFlushedRow) {
      throw StateError(
          'Linha $rownum abaixo da marca de descarga ($_highestFlushedRow): '
          'no modo streaming as linhas devem ser criadas em ordem crescente.');
    }
    final row = SXSSFRow(this, rownum);
    _window[rownum] = row;
    _flushIfNeeded();
    return row;
  }

  SXSSFRow? getRow(int rownum) => _window[rownum];

  void addMergedRegion(CellRangeAddress region) => _merges.add(region);

  void setColumnWidth(int columnIndex, double widthInChars) =>
      _colWidths[columnIndex] = widthInChars;

  void _flushIfNeeded() {
    if (rowAccessWindowSize <= 0) return;
    while (_window.length > rowAccessWindowSize) {
      _flushOldest();
    }
  }

  void _flushOldest() {
    final lowest = _window.keys.reduce((a, b) => a < b ? a : b);
    final row = _window.remove(lowest)!;
    final writer = _writer ??= SheetDataWriter(
        workbook.tempStore, 'sheet_${partName.hashCode}_${identityHashCode(this)}');
    writer.writeRow(row);
    _highestFlushedRow = row.rowNum;
  }

  /// Monta a parte worksheet.xml completa (bytes). Descarrega o restante da
  /// janela e concatena com o sheetData ja descarregado.
  Future<Uint8List> buildWorksheetBytes() async {
    // descarrega o restante da janela em ordem.
    final remaining = _window.keys.toList()..sort();
    for (final r in remaining) {
      final writer = _writer ??= SheetDataWriter(workbook.tempStore,
          'sheet_${partName.hashCode}_${identityHashCode(this)}');
      writer.writeRow(_window[r]!);
    }
    _window.clear();

    final out = BytesBuilder(copy: false);
    out.add(utf8.encode(_header()));

    final writer = _writer;
    if (writer != null) {
      final source = await writer.finish();
      out.add(await source.readAll());
      writer.release();
    }

    out.add(utf8.encode(_footer()));
    return out.toBytes();
  }

  String _header() {
    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<worksheet xmlns="')
      ..write(XSSFRelation.nsSpreadsheetMl)
      ..write('" xmlns:r="')
      ..write(XSSFRelation.nsRelationships)
      ..write('">');

    final dim = _dimensionRef();
    if (dim != null) sb..write('<dimension ref="')..write(dim)..write('"/>');

    if (_colWidths.isNotEmpty) {
      sb.write('<cols>');
      final indices = _colWidths.keys.toList()..sort();
      for (final ci in indices) {
        sb
          ..write('<col min="')
          ..write(ci + 1)
          ..write('" max="')
          ..write(ci + 1)
          ..write('" width="')
          ..write(xmlNum(_colWidths[ci]!))
          ..write('" customWidth="1"/>');
      }
      sb.write('</cols>');
    }
    sb.write('<sheetData>');
    return sb.toString();
  }

  String _footer() {
    final sb = StringBuffer()..write('</sheetData>');
    if (_merges.isNotEmpty) {
      sb..write('<mergeCells count="')..write(_merges.length)..write('">');
      for (final m in _merges) {
        sb..write('<mergeCell ref="')..write(m.formatAsString())..write('"/>');
      }
      sb.write('</mergeCells>');
    }
    sb.write('</worksheet>');
    return sb.toString();
  }

  String? _dimensionRef() {
    final writer = _writer;
    if (writer == null || writer.highestFlushedRow < 0) return null;
    final minR = writer.lowestFlushedRow;
    final maxR = writer.highestFlushedRow;
    final minC = writer.minFlushedCol < 0 ? 0 : writer.minFlushedCol;
    final maxC = writer.maxFlushedCol < 0 ? 0 : writer.maxFlushedCol;
    final first = CellReference.rowCol(minR, minC).formatAsString();
    final last = CellReference.rowCol(maxR, maxC).formatAsString();
    return first == last ? first : '$first:$last';
  }
}

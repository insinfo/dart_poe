// port of org.apache.poi.xssf.usermodel.XSSFSheet (subconjunto MVP)
//
// Le/escreve uma parte worksheet.xml: sheetData (row/c/v/f/is), dimension,
// merges e larguras de coluna. Armazenamento esparso (Map por linha/coluna).
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/sheet.dart';
import '../../ss/util/cell_range_address.dart';
import '../../ss/util/cell_reference.dart';
import 'xssf_cell.dart';
import 'xssf_relation.dart';
import 'xssf_row.dart';
import 'xssf_workbook.dart';

class XSSFSheet implements Sheet {
  final XSSFWorkbook workbook;
  @override
  final String sheetName;

  /// Nome da parte OPC (ex.: '/xl/worksheets/sheet1.xml').
  String partName;

  final Map<int, XSSFRow> _rows = {};
  final List<CellRangeAddress> _merges = [];
  final Map<int, double> _colWidths = {};

  XSSFSheet(this.workbook, this.sheetName, this.partName);

  @override
  XSSFRow createRow(int rownum) =>
      _rows.putIfAbsent(rownum, () => XSSFRow(this, rownum));

  @override
  XSSFRow? getRow(int rownum) => _rows[rownum];

  @override
  Iterable<XSSFRow> get rows {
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
  void setColumnWidth(int columnIndex, double widthInChars) =>
      _colWidths[columnIndex] = widthInChars;

  @override
  double? getColumnWidth(int columnIndex) => _colWidths[columnIndex];

  // ---- parse ----

  void loadFrom(String xml) {
    final root = XmlDocument.parse(xml).rootElement;

    final cols = root.firstChild('cols');
    if (cols != null) {
      for (final col in cols.childrenNamed('col')) {
        final min = int.tryParse(col.getAttribute('min') ?? '');
        final max = int.tryParse(col.getAttribute('max') ?? '');
        final width = double.tryParse(col.getAttribute('width') ?? '');
        if (min != null && max != null && width != null) {
          for (var c = min; c <= max; c++) {
            _colWidths[c - 1] = width;
          }
        }
      }
    }

    final sheetData = root.firstChild('sheetData');
    if (sheetData != null) {
      for (final rowEl in sheetData.childrenNamed('row')) {
        final r = int.tryParse(rowEl.getAttribute('r') ?? '');
        if (r == null) continue;
        final rowIdx = r - 1;
        final row = createRow(rowIdx);
        final ht = double.tryParse(rowEl.getAttribute('ht') ?? '');
        if (ht != null) row.heightPts = ht;
        for (final cEl in rowEl.childrenNamed('c')) {
          _parseCell(row, cEl);
        }
      }
    }

    final mc = root.firstChild('mergeCells');
    if (mc != null) {
      for (final m in mc.childrenNamed('mergeCell')) {
        final ref = m.getAttribute('ref');
        if (ref != null) _merges.add(CellRangeAddress.valueOf(ref));
      }
    }
  }

  void _parseCell(XSSFRow row, XmlElement cEl) {
    final rAttr = cEl.getAttribute('r');
    final col = rAttr != null
        ? CellReference(rAttr).col
        : (row.cells.isEmpty ? 0 : row.lastCellNum);
    final cell = row.createCell(col);

    final s = int.tryParse(cEl.getAttribute('s') ?? '');
    if (s != null) cell.loadStyleIndex(s);

    final t = cEl.getAttribute('t');
    final fEl = cEl.firstChild('f');
    final vEl = cEl.firstChild('v');
    final vText = vEl?.text;

    if (fEl != null) {
      // formula; valor em cache no <v> conforme t
      final cached = _cachedValue(t, vText);
      cell.loadFormula(fEl.text, cached);
      return;
    }

    switch (t) {
      case 's': // shared string
        final idx = int.tryParse(vText ?? '') ?? 0;
        final resolved = idx < workbook.sharedStrings.uniqueCount
            ? workbook.sharedStrings.getStringAt(idx)
            : '';
        cell.loadSharedString(idx, resolved);
      case 'inlineStr':
        final isEl = cEl.firstChild('is');
        cell.loadInlineOrStr(isEl != null ? _readInline(isEl) : (vText ?? ''));
      case 'str':
        cell.loadInlineOrStr(vText ?? '');
      case 'b':
        cell.loadBoolean(vText == '1' || vText == 'true');
      case 'e':
        cell.loadError(vText ?? '#VALUE!');
      default: // numerico
        cell.loadNumeric(double.tryParse(vText ?? '0') ?? 0);
    }
  }

  static CellValue? _cachedValue(String? t, String? vText) {
    if (vText == null) return null;
    switch (t) {
      case 'b':
        return BoolValue(vText == '1' || vText == 'true');
      case 'e':
        return ErrorValue(vText);
      case 'str':
      case 'inlineStr':
        return TextValue(vText);
      default:
        final n = double.tryParse(vText);
        return n != null ? NumberValue(n) : TextValue(vText);
    }
  }

  static String _readInline(XmlElement isEl) {
    final t = isEl.firstChild('t');
    if (t != null) return t.text;
    final sb = StringBuffer();
    for (final r in isEl.childrenNamed('r')) {
      final rt = r.firstChild('t');
      if (rt != null) sb.write(rt.text);
    }
    return sb.toString();
  }

  // ---- write ----

  String toXmlString() {
    final root = XmlElement('worksheet', [
      XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
      XmlAttribute('xmlns:r', XSSFRelation.nsRelationships),
    ]);

    final dim = _dimensionRef();
    if (dim != null) {
      root.add(XmlElement('dimension', [XmlAttribute('ref', dim)]));
    }

    if (_colWidths.isNotEmpty) {
      final cols = XmlElement('cols');
      final indices = _colWidths.keys.toList()..sort();
      for (final ci in indices) {
        cols.add(XmlElement('col', [
          XmlAttribute('min', '${ci + 1}'),
          XmlAttribute('max', '${ci + 1}'),
          XmlAttribute('width', _num(_colWidths[ci]!)),
          XmlAttribute('customWidth', '1'),
        ]));
      }
      root.add(cols);
    }

    final sheetData = XmlElement('sheetData');
    for (final row in rows) {
      sheetData.add(_writeRow(row));
    }
    root.add(sheetData);

    if (_merges.isNotEmpty) {
      final mc = XmlElement('mergeCells',
          [XmlAttribute('count', '${_merges.length}')]);
      for (final m in _merges) {
        mc.add(XmlElement('mergeCell', [XmlAttribute('ref', m.formatAsString())]));
      }
      root.add(mc);
    }

    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }

  XmlElement _writeRow(XSSFRow row) {
    final el = XmlElement('row', [XmlAttribute('r', '${row.rowNum + 1}')]);
    if (row.heightPts != null) {
      el
        ..setAttribute('ht', _num(row.heightPts!))
        ..setAttribute('customHeight', '1');
    }
    for (final cell in row.cells) {
      final ce = _writeCell(cell);
      if (ce != null) el.add(ce);
    }
    return el;
  }

  XmlElement? _writeCell(XSSFCell cell) {
    final ref = CellReference.rowCol(cell.rowIndex, cell.columnIndex)
        .formatAsString();
    final el = XmlElement('c', [XmlAttribute('r', ref)]);
    if (cell.styleIndex != 0) el.setAttribute('s', '${cell.styleIndex}');

    switch (cell.cellType) {
      case CellType.blank:
        if (cell.styleIndex == 0) return null; // nada a emitir
        return el;
      case CellType.numeric:
        el.add(XmlElement('v', null, [XmlText(_num(cell.numericCellValue))]));
      case CellType.string:
        el.setAttribute('t', 's');
        el.add(XmlElement('v', null, [XmlText('${cell.sharedStringIndex ?? 0}')]));
      case CellType.boolean:
        el.setAttribute('t', 'b');
        el.add(XmlElement('v', null, [XmlText(cell.booleanCellValue ? '1' : '0')]));
      case CellType.error:
        el.setAttribute('t', 'e');
        final code = switch (cell.value) {
          ErrorValue(:final code) => code,
          _ => '#VALUE!',
        };
        el.add(XmlElement('v', null, [XmlText(code)]));
      case CellType.formula:
        el.add(XmlElement('f', null, [XmlText(cell.cellFormula ?? '')]));
        _writeCachedValue(el, cell.value);
    }
    return el;
  }

  void _writeCachedValue(XmlElement el, CellValue value) {
    switch (value) {
      case FormulaValue(cached: final c?):
        switch (c) {
          case NumberValue(:final value):
            el.add(XmlElement('v', null, [XmlText(_num(value))]));
          case TextValue(:final value):
            el.setAttribute('t', 'str');
            el.add(XmlElement('v', null, [XmlText(value)]));
          case BoolValue(:final value):
            el.setAttribute('t', 'b');
            el.add(XmlElement('v', null, [XmlText(value ? '1' : '0')]));
          case ErrorValue(:final code):
            el.setAttribute('t', 'e');
            el.add(XmlElement('v', null, [XmlText(code)]));
          default:
            break;
        }
      default:
        break;
    }
  }

  String? _dimensionRef() {
    if (_rows.isEmpty) return null;
    var minR = 1 << 30, maxR = -1, minC = 1 << 30, maxC = -1;
    for (final row in _rows.values) {
      if (row.cells.isEmpty) continue;
      minR = row.rowNum < minR ? row.rowNum : minR;
      maxR = row.rowNum > maxR ? row.rowNum : maxR;
      final fc = row.firstCellNum, lc = row.lastCellNum - 1;
      if (fc < minC) minC = fc;
      if (lc > maxC) maxC = lc;
    }
    if (maxR < 0) return null;
    final first = CellReference.rowCol(minR, minC).formatAsString();
    final last = CellReference.rowCol(maxR, maxC).formatAsString();
    return first == last ? first : '$first:$last';
  }

  static String _num(double v) {
    if (v == v.roundToDouble() && v.abs() < 1e15) {
      return v.toInt().toString();
    }
    return v.toString();
  }
}

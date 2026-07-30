// port of org.apache.poi.xssf.usermodel.XSSFSheet (subconjunto MVP)
//
// Le/escreve uma parte worksheet.xml: sheetData (row/c/v/f/is), dimension,
// merges e larguras de coluna. Armazenamento esparso (Map por linha/coluna).
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/comment.dart';
import '../../ss/usermodel/sheet.dart';
import '../../ss/util/cell_address.dart';
import '../../ss/util/cell_range_address.dart';
import '../../ss/util/cell_reference.dart';
import '../model/comments_table.dart';
import 'xssf_cell.dart';
import 'xssf_comment.dart';
import 'xssf_drawing.dart';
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

  final List<XmlAttribute> _rootAttributes = [];
  final List<XmlNode> _unhandledNodes = [];
  XSSFDrawing? _drawing;
  String? _drawingRelId;
  CommentsTable? _commentsTable;
  String? _commentsRelId;

  static const Map<String, int> _worksheetTagOrder = {
    'sheetPr': 10,
    'dimension': 20,
    'sheetViews': 30,
    'sheetFormatPr': 40,
    'cols': 50,
    'sheetData': 60,
    'sheetCalcPr': 70,
    'protectedRanges': 80,
    'phoneticPr': 90,
    'mergeCells': 100,
    'conditionalFormatting': 110,
    'dataValidations': 120,
    'hyperlinks': 130,
    'printOptions': 140,
    'pageMargins': 150,
    'pageSetup': 160,
    'headerFooter': 170,
    'rowBreaks': 180,
    'colBreaks': 190,
    'customProperties': 200,
    'cellWatchPr': 210,
    'ignoredErrors': 220,
    'smartTags': 230,
    'drawing': 240,
    'legacyDrawing': 250,
    'legacyDrawingHF': 260,
    'drawingHF': 270,
    'picture': 280,
    'oleObjects': 290,
    'controls': 300,
    'webPublishItems': 310,
    'tableParts': 320,
    'extLst': 330,
  };

  XSSFSheet(this.workbook, this.sheetName, this.partName);

  CommentsTable getCommentsTable([bool createIfAbsent = false]) {
    if (_commentsTable == null && createIfAbsent) {
      _commentsTable = CommentsTable();
    }
    return _commentsTable ??= CommentsTable();
  }

  CommentsTable? get commentsTable => _commentsTable;

  XSSFComment? getCellComment(CellAddress address) {
    return _commentsTable?.findCellComment(address);
  }

  void setCellComment(CellAddress address, Comment comment) {
    final tbl = getCommentsTable(true);
    if (comment is XSSFComment && comment.commentsTable == tbl) {
      return;
    }
    tbl.newComment(
      address,
      author: comment.author,
      text: comment.string,
      anchor: comment.clientAnchor,
    );
  }

  void removeCellComment(CellAddress address) {
    _commentsTable?.removeComment(address);
  }

  XSSFDrawing createDrawingPatriarch() {
    if (_drawing != null) return _drawing!;
    final sheetIdx = workbook.sheets.toList().indexOf(this) + 1;
    final drawingPartName = '/xl/drawings/drawing$sheetIdx.xml';
    final part = workbook.package.getPart(drawingPartName) ??
        workbook.package.createPart(drawingPartName, XSSFRelation.ctDrawing);
    part.contentType = XSSFRelation.ctDrawing;
    _drawing = XSSFDrawing(this, part);

    final sheetPart = workbook.package.getPart(partName);
    if (sheetPart != null) {
      var rel = sheetPart.getRelationships().byType(XSSFRelation.relDrawing).firstOrNull;
      rel ??= sheetPart.addRelationship(XSSFRelation.relDrawing, drawingPartName);
      _drawingRelId = rel.id;
    }
    return _drawing!;
  }

  XSSFDrawing? get drawing => _drawing;
  set drawingRelId(String? id) => _drawingRelId = id;
  String? get commentsRelId => _commentsRelId;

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
    _rootAttributes.clear();
    _rootAttributes.addAll(root.attributes.map((a) => a.copy()));

    final sheetPart = workbook.package.getPart(partName);
    if (sheetPart != null) {
      final rel = sheetPart.getRelationships().byType(XSSFRelation.relDrawing).firstOrNull;
      if (rel != null) {
        final target = sheetPart.relatedPart(rel);
        if (target != null) {
          _drawing = XSSFDrawing(this, target);
          _drawingRelId = rel.id;
        }
      }

      final commRel = sheetPart.getRelationships().byType(XSSFRelation.relComments).firstOrNull;
      if (commRel != null) {
        final commTarget = sheetPart.relatedPart(commRel);
        if (commTarget != null) {
          _commentsTable = CommentsTable.parse(commTarget.getString());
          _commentsRelId = commRel.id;
        }
      }
    }

    _unhandledNodes.clear();
    for (final child in root.children) {
      if (child is XmlElement) {
        switch (child.qname) {
          case 'cols':
            for (final col in child.childrenNamed('col')) {
              final min = int.tryParse(col.getAttribute('min') ?? '');
              final max = int.tryParse(col.getAttribute('max') ?? '');
              final width = double.tryParse(col.getAttribute('width') ?? '');
              if (min != null && max != null && width != null) {
                for (var c = min; c <= max; c++) {
                  _colWidths[c - 1] = width;
                }
              }
            }
          case 'sheetData':
            for (final rowEl in child.childrenNamed('row')) {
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
          case 'mergeCells':
            for (final m in child.childrenNamed('mergeCell')) {
              final ref = m.getAttribute('ref');
              if (ref != null) _merges.add(CellRangeAddress.valueOf(ref));
            }
          case 'dimension':
            // recalculated on save
            break;
          default:
            _unhandledNodes.add(child.copy());
        }
      } else {
        _unhandledNodes.add(child.copy());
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
    final attrs = _rootAttributes.isNotEmpty
        ? _rootAttributes.map((a) => a.copy()).toList()
        : [
            XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
            XmlAttribute('xmlns:r', XSSFRelation.nsRelationships),
          ];

    if (!attrs.any((a) => a.qname == 'xmlns')) {
      attrs.add(XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl));
    }
    if (!attrs.any((a) => a.qname == 'xmlns:r')) {
      attrs.add(XmlAttribute('xmlns:r', XSSFRelation.nsRelationships));
    }

    final children = <XmlNode>[];
    for (final node in _unhandledNodes) {
      children.add(node.copy());
    }

    final dim = _dimensionRef();
    if (dim != null) {
      children.add(XmlElement('dimension', [XmlAttribute('ref', dim)]));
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
      children.add(cols);
    }

    final sheetData = XmlElement('sheetData');
    for (final row in rows) {
      sheetData.add(_writeRow(row));
    }
    children.add(sheetData);

    if (_merges.isNotEmpty) {
      final mc = XmlElement('mergeCells',
          [XmlAttribute('count', '${_merges.length}')]);
      for (final m in _merges) {
        mc.add(XmlElement('mergeCell', [XmlAttribute('ref', m.formatAsString())]));
      }
      children.add(mc);
    }

    if (_drawingRelId != null) {
      final hasDrawing = children.whereType<XmlElement>().any((e) => e.qname == 'drawing');
      if (!hasDrawing) {
        children.add(XmlElement('drawing', [
          XmlAttribute('r:id', _drawingRelId!),
        ]));
      }
    }

    final elementList = children.whereType<XmlElement>().toList();
    final nonElements = children.where((n) => n is! XmlElement).toList();

    elementList.sort((a, b) {
      final orderA = _worksheetTagOrder[a.qname] ?? 999;
      final orderB = _worksheetTagOrder[b.qname] ?? 999;
      return orderA.compareTo(orderB);
    });

    final root = XmlElement('worksheet', attrs, [...nonElements, ...elementList]);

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

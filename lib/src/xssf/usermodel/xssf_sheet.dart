// port of org.apache.poi.xssf.usermodel.XSSFSheet (subconjunto MVP)
//
// Le/escreve uma parte worksheet.xml: sheetData (row/c/v/f/is), dimension,
// merges e larguras de coluna. Armazenamento esparso (Map por linha/coluna).
library;

import '../../common/xml/dom.dart';
import '../../ooxml/opc/package_relationship.dart';
import '../../ss/usermodel/cell_type.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/usermodel/comment.dart';
import '../../ss/usermodel/data_validation.dart';
import '../../ss/usermodel/data_validation_helper.dart';
import '../../ss/usermodel/header_footer.dart';
import '../../ss/usermodel/hyperlink.dart';
import '../../ss/usermodel/page_margin.dart';
import '../../ss/usermodel/print_setup.dart';
import '../../ss/usermodel/sheet.dart';
import '../../ss/usermodel/sheet_conditional_formatting.dart';
import '../../ss/usermodel/sheet_protection.dart';
import '../../ss/util/cell_address.dart';
import '../../ss/util/cell_range_address.dart';
import '../../ss/util/cell_reference.dart';
import '../model/comments_table.dart';
import 'xssf_cell.dart';
import 'xssf_comment.dart';
import 'xssf_conditional_formatting.dart';
import 'xssf_data_validation.dart';
import 'xssf_data_validation_helper.dart';
import 'xssf_drawing.dart';
import 'xssf_hyperlink.dart';
import 'xssf_pivot_table.dart';
import 'xssf_relation.dart';
import 'xssf_row.dart';
import 'xssf_sheet_conditional_formatting.dart';
import 'xssf_table.dart';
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
  CellRangeAddress? _autoFilter;
  final Map<String, XSSFHyperlink> _hyperlinks = {};
  final List<XSSFDataValidation> _dataValidations = [];
  final List<XSSFConditionalFormatting> _conditionalFormattings = [];
  final List<XSSFTable> _tables = [];
  final List<XSSFPivotTable> _pivotTables = [];
  SheetProtection _sheetProtection = SheetProtection();
  Header _header = Header();
  Footer _footer = Footer();
  final PrintSetup _printSetup = PrintSetup();
  final PageMargin _pageMargins = PageMargin();
  final Set<int> _rowBreaks = {};
  final Set<int> _colBreaks = {};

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
    'sheetProtection': 75,
    'protectedRanges': 80,
    'autoFilter': 85,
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

  @override
  CellRangeAddress? get autoFilter => _autoFilter;

  @override
  void setAutoFilter(CellRangeAddress range) => _autoFilter = range;

  @override
  DataValidationHelper getDataValidationHelper() => const XSSFDataValidationHelper();

  @override
  List<XSSFDataValidation> getDataValidations() => List.unmodifiable(_dataValidations);

  @override
  void addValidationData(DataValidation dataValidation) {
    if (dataValidation is XSSFDataValidation) {
      _dataValidations.add(dataValidation);
    }
  }

  @override
  SheetConditionalFormatting getSheetConditionalFormatting() =>
      XSSFSheetConditionalFormatting(this);

  List<XSSFConditionalFormatting> get conditionalFormattings =>
      _conditionalFormattings;

  @override
  SheetProtection get sheetProtection => _sheetProtection;

  @override
  bool get isProtected => _sheetProtection.isProtected;

  @override
  void protectSheet(String? password, {String? algorithm}) {
    _sheetProtection.setPassword(password, algorithm: algorithm);
  }

  @override
  bool validateSheetPassword(String password) =>
      _sheetProtection.validatePassword(password);

  @override
  Header get header => _header;

  @override
  Footer get footer => _footer;

  @override
  PrintSetup get printSetup => _printSetup;

  @override
  PageMargin get pageMargins => _pageMargins;

  @override
  List<int> get rowBreaks => (_rowBreaks.toList()..sort());

  @override
  List<int> get colBreaks => (_colBreaks.toList()..sort());

  @override
  void setRowBreak(int row) => _rowBreaks.add(row);

  @override
  void removeRowBreak(int row) => _rowBreaks.remove(row);

  @override
  void setColumnBreak(int column) => _colBreaks.add(column);

  @override
  void removeColumnBreak(int column) => _colBreaks.remove(column);

  List<XSSFTable> get tables => List.unmodifiable(_tables);

  XSSFTable createTable([CellRangeAddress? range]) {
    var maxId = 0;
    for (final s in workbook.sheets) {
      for (final t in s.tables) {
        if (t.id > maxId) maxId = t.id;
      }
    }
    final nextId = maxId + 1;
    final tbl = XSSFTable(
      this,
      id: nextId,
      name: 'Table$nextId',
      displayName: 'Table$nextId',
      range: range,
      partName: '/xl/tables/table$nextId.xml',
    );
    _tables.add(tbl);
    return tbl;
  }

  List<XSSFPivotTable> get pivotTables => List.unmodifiable(_pivotTables);

  XSSFPivotTable createPivotTable(
    CellRangeAddress sourceRange,
    CellReference targetCell, [
    XSSFSheet? sourceSheet,
  ]) {
    final srcSheet = sourceSheet ?? this;
    var maxId = 0;
    for (final s in workbook.sheets) {
      for (final pt in s.pivotTables) {
        if (pt.id > maxId) maxId = pt.id;
      }
    }
    final nextId = maxId + 1;
    final ptPartName = '/xl/pivotTables/pivotTable$nextId.xml';
    final cdPartName = '/xl/pivotCache/pivotCacheDefinition$nextId.xml';

    final ptPart = workbook.package.getPart(ptPartName) ??
        workbook.package.createPart(ptPartName, XSSFRelation.ctPivotTable);
    final cdPart = workbook.package.getPart(cdPartName) ??
        workbook.package.createPart(cdPartName, XSSFRelation.ctPivotCacheDefinition);

    final pt = XSSFPivotTable(
      parentSheet: this,
      dataSheet: srcSheet,
      sourceRange: sourceRange,
      targetCell: targetCell,
      pivotTablePart: ptPart,
      cacheDefinitionPart: cdPart,
      id: nextId,
      cacheRelId: 'rId1',
    );
    _pivotTables.add(pt);
    return pt;
  }

  XSSFHyperlink? getHyperlink(int row, int col) => _hyperlinks['$row:$col'];

  void setHyperlink(XSSFHyperlink link) {
    for (var r = link.firstRow; r <= link.lastRow; r++) {
      for (var c = link.firstColumn; c <= link.lastColumn; c++) {
        _hyperlinks['$r:$c'] = link;
      }
    }
  }

  void removeHyperlink(int row, int col) {
    final link = _hyperlinks.remove('$row:$col');
    if (link != null) {
      for (var r = link.firstRow; r <= link.lastRow; r++) {
        for (var c = link.firstColumn; c <= link.lastColumn; c++) {
          _hyperlinks.remove('$r:$c');
        }
      }
    }
  }

  List<XSSFHyperlink> get hyperlinks {
    final set = <XSSFHyperlink>{};
    set.addAll(_hyperlinks.values);
    return set.toList();
  }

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
          case 'autoFilter':
            final ref = child.getAttribute('ref');
            if (ref != null) _autoFilter = CellRangeAddress.valueOf(ref);
          case 'hyperlinks':
            for (final h in child.childrenNamed('hyperlink')) {
              final ref = h.getAttribute('ref');
              if (ref == null) continue;
              final rId = h.getAttribute('r:id') ?? h.getAttribute('id');
              final location = h.getAttribute('location');
              final display = h.getAttribute('display');
              final tooltip = h.getAttribute('tooltip');

              var type = HyperlinkType.url;
              var address = '';

              if (rId != null && sheetPart != null) {
                final rel = sheetPart.getRelationships().byId(rId);
                if (rel != null) {
                  address = rel.target;
                  if (address.startsWith('mailto:')) {
                    type = HyperlinkType.email;
                  } else if (address.startsWith('http://') ||
                      address.startsWith('https://')) {
                    type = HyperlinkType.url;
                  } else {
                    type = HyperlinkType.file;
                  }
                }
              } else if (location != null) {
                type = HyperlinkType.document;
                address = location;
              }

              final link = XSSFHyperlink(type,
                  address: address, label: display, location: location)
                ..cellRef = ref
                ..tooltip = tooltip
                ..relationshipId = rId;

              setHyperlink(link);
            }
          case 'conditionalFormatting':
            _conditionalFormattings.add(XSSFConditionalFormatting.fromXml(child));
          case 'dataValidations':
            for (final dvEl in child.childrenNamed('dataValidation')) {
              _dataValidations.add(XSSFDataValidation.fromXml(dvEl));
            }
          case 'dimension':
            // recalculated on save
            break;
          case 'sheetProtection':
            _sheetProtection = SheetProtection.fromXml(child);
          case 'headerFooter':
            final oddH = child.firstChild('oddHeader')?.text;
            if (oddH != null) _header = Header.fromRawText(oddH);
            final oddF = child.firstChild('oddFooter')?.text;
            if (oddF != null) _footer = Footer.fromRawText(oddF);
          case 'pageMargins':
            final l = double.tryParse(child.getAttribute('left') ?? '');
            if (l != null) _pageMargins.left = l;
            final r = double.tryParse(child.getAttribute('right') ?? '');
            if (r != null) _pageMargins.right = r;
            final t = double.tryParse(child.getAttribute('top') ?? '');
            if (t != null) _pageMargins.top = t;
            final b = double.tryParse(child.getAttribute('bottom') ?? '');
            if (b != null) _pageMargins.bottom = b;
            final h = double.tryParse(child.getAttribute('header') ?? '');
            if (h != null) _pageMargins.header = h;
            final f = double.tryParse(child.getAttribute('footer') ?? '');
            if (f != null) _pageMargins.footer = f;
          case 'pageSetup':
            final ps = int.tryParse(child.getAttribute('paperSize') ?? '');
            if (ps != null) _printSetup.paperSize = ps;
            final scale = int.tryParse(child.getAttribute('scale') ?? '');
            if (scale != null) _printSetup.scale = scale;
            final orient = child.getAttribute('orientation');
            if (orient != null) {
              _printSetup.landscape = orient.toLowerCase() == 'landscape';
            }
          case 'rowBreaks':
            for (final brk in child.childrenNamed('brk')) {
              final id = int.tryParse(brk.getAttribute('id') ?? '');
              if (id != null) _rowBreaks.add(id);
            }
          case 'colBreaks':
            for (final brk in child.childrenNamed('brk')) {
              final id = int.tryParse(brk.getAttribute('id') ?? '');
              if (id != null) _colBreaks.add(id);
            }
          case 'tableParts':
            final sheetPart = workbook.package.getPart(partName);
            if (sheetPart != null) {
              for (final tp in child.childrenNamed('tablePart')) {
                final rId = tp.getAttribute('r:id') ?? tp.getAttribute('id');
                if (rId != null) {
                  final rel = sheetPart.getRelationships().byId(rId);
                  if (rel != null) {
                    final target = sheetPart.relatedPart(rel);
                    if (target != null) {
                      final doc = XmlDocument.parse(target.getString());
                      final tbl = XSSFTable.fromXml(doc.rootElement, this, target.partName);
                      _tables.add(tbl);
                    }
                  }
                }
              }
            }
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

    if (_autoFilter != null) {
      children.add(XmlElement('autoFilter', [
        XmlAttribute('ref', _autoFilter!.formatAsString()),
      ]));
    }

    final uniqueLinks = hyperlinks;
    if (uniqueLinks.isNotEmpty) {
      final sheetPart = workbook.package.getPart(partName);
      final hlElement = XmlElement('hyperlinks');
      for (final link in uniqueLinks) {
        final attrs = <XmlAttribute>[
          XmlAttribute('ref', link.cellRef),
        ];

        if (link.type == HyperlinkType.document) {
          attrs.add(XmlAttribute('location', link.location ?? link.address));
        } else if (sheetPart != null) {
          var rId = link.relationshipId;
          if (rId == null) {
            final rel = sheetPart.addRelationship(
              XSSFRelation.relHyperlink,
              link.address,
              mode: TargetMode.external,
            );
            rId = rel.id;
            link.relationshipId = rId;
          }
          attrs.add(XmlAttribute('r:id', rId));
        }

        if (link.label != null && link.label!.isNotEmpty) {
          attrs.add(XmlAttribute('display', link.label!));
        }
        if (link.tooltip != null && link.tooltip!.isNotEmpty) {
          attrs.add(XmlAttribute('tooltip', link.tooltip!));
        }

        hlElement.add(XmlElement('hyperlink', attrs));
      }
      children.add(hlElement);
    }

    for (final cf in _conditionalFormattings) {
      children.add(cf.toXmlNode());
    }

    if (_dataValidations.isNotEmpty) {
      final dvs = XmlElement('dataValidations', [
        XmlAttribute('count', '${_dataValidations.length}'),
      ]);
      for (final dv in _dataValidations) {
        dvs.add(dv.toXmlNode());
      }
      children.add(dvs);
    }

    if (_drawingRelId != null) {
      final hasDrawing = children.whereType<XmlElement>().any((e) => e.qname == 'drawing');
      if (!hasDrawing) {
        children.add(XmlElement('drawing', [
          XmlAttribute('r:id', _drawingRelId!),
        ]));
      }
    }

    if (_sheetProtection.isProtected) {
      children.add(_sheetProtection.toXmlNode());
    }

    final pmAttrs = [
      XmlAttribute('left', _num(_pageMargins.left)),
      XmlAttribute('right', _num(_pageMargins.right)),
      XmlAttribute('top', _num(_pageMargins.top)),
      XmlAttribute('bottom', _num(_pageMargins.bottom)),
      XmlAttribute('header', _num(_pageMargins.header)),
      XmlAttribute('footer', _num(_pageMargins.footer)),
    ];
    children.add(XmlElement('pageMargins', pmAttrs));

    final psAttrs = [
      XmlAttribute('paperSize', '${_printSetup.paperSize}'),
      XmlAttribute('orientation', _printSetup.landscape ? 'landscape' : 'portrait'),
      XmlAttribute('scale', '${_printSetup.scale}'),
    ];
    children.add(XmlElement('pageSetup', psAttrs));

    final rawHeader = _header.toRawText();
    final rawFooter = _footer.toRawText();
    if (rawHeader.isNotEmpty || rawFooter.isNotEmpty) {
      final hfChildren = <XmlNode>[];
      if (rawHeader.isNotEmpty) {
        hfChildren.add(XmlElement('oddHeader', null, [XmlText(rawHeader)]));
      }
      if (rawFooter.isNotEmpty) {
        hfChildren.add(XmlElement('oddFooter', null, [XmlText(rawFooter)]));
      }
      children.add(XmlElement('headerFooter', null, hfChildren));
    }

    if (_rowBreaks.isNotEmpty) {
      final rbAttrs = [
        XmlAttribute('count', '${_rowBreaks.length}'),
        XmlAttribute('manualBreakCount', '${_rowBreaks.length}'),
      ];
      final rbChildren = <XmlNode>[];
      for (final id in rowBreaks) {
        rbChildren.add(XmlElement('brk', [
          XmlAttribute('id', '$id'),
          XmlAttribute('max', '16383'),
          XmlAttribute('man', '1'),
        ]));
      }
      children.add(XmlElement('rowBreaks', rbAttrs, rbChildren));
    }

    if (_colBreaks.isNotEmpty) {
      final cbAttrs = [
        XmlAttribute('count', '${_colBreaks.length}'),
        XmlAttribute('manualBreakCount', '${_colBreaks.length}'),
      ];
      final cbChildren = <XmlNode>[];
      for (final id in colBreaks) {
        cbChildren.add(XmlElement('brk', [
          XmlAttribute('id', '$id'),
          XmlAttribute('max', '1048575'),
          XmlAttribute('man', '1'),
        ]));
      }
      children.add(XmlElement('colBreaks', cbAttrs, cbChildren));
    }

    if (_tables.isNotEmpty) {
      final sheetPart = workbook.package.getPart(partName);
      final tpChildren = <XmlNode>[];
      for (final tbl in _tables) {
        final tPartName = tbl.partName ?? '/xl/tables/table${tbl.id}.xml';
        tbl.partName = tPartName;
        final tblPart = workbook.package.getPart(tPartName) ??
            workbook.package.createPart(tPartName, XSSFRelation.ctTable);
        tblPart.contentType = XSSFRelation.ctTable;
        tblPart.setString(tbl.toXml());

        if (sheetPart != null) {
          var rel = sheetPart.getRelationships().all.where((r) => r.target == tPartName).firstOrNull;
          rel ??= sheetPart.addRelationship(XSSFRelation.relTable, tPartName);
          tpChildren.add(XmlElement('tablePart', [XmlAttribute('r:id', rel.id)]));
        }
      }
      if (tpChildren.isNotEmpty) {
        children.add(XmlElement(
          'tableParts',
          [XmlAttribute('count', '${tpChildren.length}')],
          tpChildren,
        ));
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

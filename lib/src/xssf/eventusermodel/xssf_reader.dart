// port of org.apache.poi.xssf.eventusermodel.XSSFReader + XSSFSheetXMLHandler
// (subconjunto MVP)
//
// Leitura de baixa memoria: percorre o worksheet.xml via SAX e emite um callback
// por linha, sem materializar DOM nem o modelo de celulas completo.
// Ver docs/07-performance.md §7.3.
library;

import 'dart:typed_data';

import '../../common/util/iterables.dart';
import '../../common/xml/dom.dart';
import '../../common/xml/sax.dart';
import '../../ooxml/opc/opc.dart';
import '../../ss/usermodel/cell_value.dart';
import '../../ss/util/cell_reference.dart';
import '../model/shared_strings_table.dart';
import '../usermodel/xssf_relation.dart';
import 'streaming_cell.dart';

/// Descricao de uma planilha (nome + parte).
class SheetRef {
  final String name;
  final PackagePart part;
  SheetRef(this.name, this.part);
}

typedef RowCallback = void Function(int rowIndex, List<StreamingCell> cells);

class XSSFReader {
  final OPCPackage package;
  final PackagePart workbookPart;
  final SharedStringsTable sharedStrings;

  XSSFReader._(this.package, this.workbookPart, this.sharedStrings);

  factory XSSFReader(OPCPackage package) {
    final rootRel = package
        .getRelationships()
        .byType(XSSFRelation.relOfficeDocument)
        .firstOrNull;
    if (rootRel == null) {
      throw const FormatException('XLSX invalido: officeDocument ausente.');
    }
    final wbPart = package.relatedPart(rootRel)!;

    final wbRels = wbPart.getRelationships();
    SharedStringsTable sst;
    final sstRel = wbRels.byType(XSSFRelation.relSharedStrings).firstOrNull;
    if (sstRel != null) {
      sst = SharedStringsTable.parse(wbPart.relatedPart(sstRel)!.getString());
    } else {
      sst = SharedStringsTable();
    }
    return XSSFReader._(package, wbPart, sst);
  }

  factory XSSFReader.fromBytes(Uint8List bytes) =>
      XSSFReader(OPCPackage.open(bytes));

  /// Planilhas na ordem do workbook.xml.
  List<SheetRef> get sheets {
    final result = <SheetRef>[];
    final wbRels = workbookPart.getRelationships();
    final root = XmlDocument.parse(workbookPart.getString()).rootElement;
    final sheetsEl = root.firstChild('sheets');
    if (sheetsEl == null) return result;
    for (final sheetEl in sheetsEl.childrenNamed('sheet')) {
      final name = sheetEl.getAttribute('name') ?? 'Sheet';
      final rid = sheetEl.getAttribute('r:id');
      final rel = rid != null ? wbRels.byId(rid) : null;
      final part = rel != null ? workbookPart.relatedPart(rel) : null;
      if (part != null) result.add(SheetRef(name, part));
    }
    return result;
  }

  /// Percorre a planilha [sheetName] emitindo [onRow] por linha.
  void parseSheet(String sheetName, RowCallback onRow) {
    final ref = sheets.firstOrNull2((s) => s.name == sheetName);
    if (ref == null) {
      throw ArgumentError('Planilha nao encontrada: $sheetName');
    }
    parseSheetPart(ref.part, onRow);
  }

  /// Percorre a planilha no indice [index].
  void parseSheetAt(int index, RowCallback onRow) =>
      parseSheetPart(sheets[index].part, onRow);

  void parseSheetPart(PackagePart part, RowCallback onRow) {
    final handler = _SheetHandler(sharedStrings, onRow);
    XmlSaxParser.parseBytes(part.getBytes(), handler);
  }
}

extension _FirstWhereOrNull<T> on Iterable<T> {
  T? firstOrNull2(bool Function(T) test) {
    for (final e in this) {
      if (test(e)) return e;
    }
    return null;
  }
}

class _SheetHandler extends XmlSaxHandler {
  final SharedStringsTable _sst;
  final RowCallback _onRow;

  _SheetHandler(this._sst, this._onRow);

  int _rowIndex = -1;
  List<StreamingCell> _cells = [];

  int _col = -1;
  String _type = '';
  final StringBuffer _value = StringBuffer();
  final StringBuffer _formula = StringBuffer();
  bool _hasFormula = false;
  bool _inV = false;
  bool _inF = false;
  bool _inInline = false;

  @override
  void startElement(
      String qname, List<XmlSaxAttribute> attributes, bool selfClosing) {
    switch (qname) {
      case 'row':
        _rowIndex = (_intAttr(attributes, 'r') ?? 1) - 1;
        _cells = [];
      case 'c':
        final r = _attr(attributes, 'r');
        _col = r != null ? CellReference(r).col : _col + 1;
        _type = _attr(attributes, 't') ?? '';
        _value.clear();
        _formula.clear();
        _hasFormula = false;
      case 'f':
        _inF = true;
      case 'v':
        _inV = true;
      case 'is':
        _inInline = true;
        _type = 'inlineStr';
    }
  }

  @override
  void characters(String text) {
    if (_inV) _value.write(text);
    if (_inF) _formula.write(text);
    if (_inInline) _value.write(text);
  }

  @override
  void endElement(String qname) {
    switch (qname) {
      case 'v':
        _inV = false;
      case 'f':
        _inF = false;
        _hasFormula = true;
      case 'is':
        _inInline = false;
      case 'c':
        _cells.add(StreamingCell(_rowIndex, _col, _buildValue()));
      case 'row':
        _onRow(_rowIndex, _cells);
    }
  }

  CellValue _buildValue() {
    final raw = _value.toString();
    if (_hasFormula) {
      return FormulaValue(_formula.toString(), cached: _rawToValue(raw));
    }
    switch (_type) {
      case 's':
        final idx = int.tryParse(raw) ?? 0;
        return TextValue(
            idx < _sst.uniqueCount ? _sst.getStringAt(idx) : '');
      case 'inlineStr':
      case 'str':
        return TextValue(raw);
      case 'b':
        return BoolValue(raw == '1' || raw == 'true');
      case 'e':
        return ErrorValue(raw.isEmpty ? '#VALUE!' : raw);
      default:
        if (raw.isEmpty) return const BlankValue();
        return NumberValue(double.tryParse(raw) ?? 0);
    }
  }

  CellValue? _rawToValue(String raw) {
    if (raw.isEmpty) return null;
    switch (_type) {
      case 'b':
        return BoolValue(raw == '1' || raw == 'true');
      case 'e':
        return ErrorValue(raw);
      case 'str':
      case 'inlineStr':
        return TextValue(raw);
      default:
        final n = double.tryParse(raw);
        return n != null ? NumberValue(n) : TextValue(raw);
    }
  }

  static String? _attr(List<XmlSaxAttribute> attrs, String name) {
    for (final a in attrs) {
      if (a.qname == name) return a.value;
    }
    return null;
  }

  static int? _intAttr(List<XmlSaxAttribute> attrs, String name) {
    final v = _attr(attrs, name);
    return v != null ? int.tryParse(v) : null;
  }
}

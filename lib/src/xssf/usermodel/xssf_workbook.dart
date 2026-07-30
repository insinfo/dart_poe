// port of org.apache.poi.xssf.usermodel.XSSFWorkbook (subconjunto MVP)
//
// Orquestra o pacote OPC + sheets + sharedStrings + styles. Le e escreve .xlsx.
library;

import 'dart:typed_data';

import '../../common/util/iterables.dart';
import '../../common/xml/dom.dart';
import '../../ooxml/opc/opc.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/workbook.dart';
import '../model/shared_strings_table.dart';
import '../model/styles_table.dart';
import 'xssf_cell_style.dart';
import 'xssf_font.dart';
import 'xssf_relation.dart';
import 'xssf_sheet.dart';

class XSSFWorkbook implements Workbook {
  final OPCPackage package;
  final SharedStringsTable sharedStrings;
  final StylesTable stylesTable;

  final List<XSSFSheet> _sheets = [];
  bool date1904 = false;

  int? _defaultDateStyleIndex;

  XSSFWorkbook._(this.package, this.sharedStrings, this.stylesTable);

  /// Novo workbook vazio.
  factory XSSFWorkbook() {
    final pkg = OPCPackage.create();
    return XSSFWorkbook._(pkg, SharedStringsTable(), StylesTable.createDefault());
  }

  /// Abre um .xlsx a partir de bytes.
  factory XSSFWorkbook.fromBytes(Uint8List bytes) {
    final pkg = OPCPackage.open(bytes);

    // 1. localizar a parte workbook via relacao officeDocument.
    final rootRel = pkg
        .getRelationships()
        .byType(XSSFRelation.relOfficeDocument)
        .firstOrNull;
    if (rootRel == null) {
      throw const FormatException('XLSX invalido: officeDocument ausente.');
    }
    final wbPart = pkg.relatedPart(rootRel)!;

    // 2. sharedStrings + styles (via relacoes do workbook).
    final wbRels = wbPart.getRelationships();
    SharedStringsTable sst;
    final sstRel = wbRels.byType(XSSFRelation.relSharedStrings).firstOrNull;
    if (sstRel != null) {
      sst = SharedStringsTable.parse(wbPart.relatedPart(sstRel)!.getString());
    } else {
      sst = SharedStringsTable();
    }
    StylesTable styles;
    final stylesRel = wbRels.byType(XSSFRelation.relStyles).firstOrNull;
    if (stylesRel != null) {
      styles = StylesTable.parse(wbPart.relatedPart(stylesRel)!.getString());
    } else {
      styles = StylesTable.createDefault();
    }

    final wb = XSSFWorkbook._(pkg, sst, styles);

    // 3. parse workbook.xml: date1904 + sheets.
    final wbDoc = XmlDocument.parse(wbPart.getString()).rootElement;
    final wbPr = wbDoc.firstChild('workbookPr');
    if (wbPr != null) {
      final d = wbPr.getAttribute('date1904');
      wb.date1904 = d == '1' || d == 'true';
    }
    final sheetsEl = wbDoc.firstChild('sheets');
    if (sheetsEl != null) {
      for (final sheetEl in sheetsEl.childrenNamed('sheet')) {
        final name = sheetEl.getAttribute('name') ?? 'Sheet';
        final rid = sheetEl.getAttribute('r:id');
        final rel = rid != null ? wbRels.byId(rid) : null;
        final part = rel != null ? wbPart.relatedPart(rel) : null;
        final partName = part?.partName ?? '/xl/worksheets/sheet${wb._sheets.length + 1}.xml';
        final sheet = XSSFSheet(wb, name, partName);
        if (part != null) sheet.loadFrom(part.getString());
        wb._sheets.add(sheet);
      }
    }
    return wb;
  }

  @override
  XSSFSheet createSheet([String? sheetName]) {
    final name = sheetName ?? 'Sheet${_sheets.length + 1}';
    if (getSheet(name) != null) {
      throw ArgumentError('Ja existe uma planilha chamada "$name"');
    }
    final idx = _sheets.length + 1;
    final sheet = XSSFSheet(this, name, '/xl/worksheets/sheet$idx.xml');
    _sheets.add(sheet);
    return sheet;
  }

  @override
  int get numberOfSheets => _sheets.length;
  @override
  XSSFSheet getSheetAt(int index) => _sheets[index];
  @override
  XSSFSheet? getSheet(String name) {
    for (final s in _sheets) {
      if (s.sheetName == name) return s;
    }
    return null;
  }

  @override
  Iterable<XSSFSheet> get sheets => List.unmodifiable(_sheets);

  @override
  XSSFCellStyle createCellStyle() =>
      XSSFCellStyle(stylesTable, stylesTable.createXf());

  @override
  XSSFFont createFont() => XSSFFont(FontRecord());

  @override
  int createDataFormat(String format) => stylesTable.putNumberFormat(format);

  /// Estilo de data padrao (formato 14 = m/d/yy), criado sob demanda.
  CellStyle get defaultDateStyle {
    final existing = _defaultDateStyleIndex;
    if (existing != null) return XSSFCellStyle(stylesTable, existing);
    final style = createCellStyle()..dataFormat = 14;
    _defaultDateStyleIndex = style.index;
    return style;
  }

  // ---- escrita ----

  @override
  Uint8List saveToBytes() {
    // 1. content types
    package.contentTypes
      ..addDefault('rels',
          'application/vnd.openxmlformats-package.relationships+xml')
      ..addDefault('xml', 'application/xml');

    // 2. parte workbook
    final wbPart = package.getPart('/xl/workbook.xml') ??
        package.createPart('/xl/workbook.xml', XSSFRelation.ctWorkbook);
    wbPart.contentType = XSSFRelation.ctWorkbook;
    package.contentTypes.addOverride('/xl/workbook.xml', XSSFRelation.ctWorkbook);

    // 3. relacao de pacote -> workbook (se ainda nao existe)
    if (package
        .getRelationships()
        .byType(XSSFRelation.relOfficeDocument)
        .isEmpty) {
      package.addRelationship(
          XSSFRelation.relOfficeDocument, '/xl/workbook.xml',
          id: 'rId1');
    }

    // 4. sheets -> partes + relacoes do workbook
    final wbRels = wbPart.getRelationships();
    final sheetRelIds = <XSSFSheet, String>{};
    for (var i = 0; i < _sheets.length; i++) {
      final sheet = _sheets[i];
      final part = package.getPart(sheet.partName) ??
          package.createPart(sheet.partName, XSSFRelation.ctWorksheet);
      part.contentType = XSSFRelation.ctWorksheet;
      package.contentTypes.addOverride(sheet.partName, XSSFRelation.ctWorksheet);
      part.setString(sheet.toXmlString());

      // relacao workbook -> sheet
      var rel = wbRels.byType(XSSFRelation.relWorksheet).where((r) {
        return PackagingURIHelper.resolvePartName(wbPart.partName, r.target) ==
            sheet.partName;
      }).firstOrNull;
      rel ??= wbPart.addRelationship(XSSFRelation.relWorksheet, sheet.partName);
      sheetRelIds[sheet] = rel.id;
    }

    // 5. styles
    final stylesPart = package.getPart('/xl/styles.xml') ??
        package.createPart('/xl/styles.xml', XSSFRelation.ctStyles);
    stylesPart.contentType = XSSFRelation.ctStyles;
    package.contentTypes.addOverride('/xl/styles.xml', XSSFRelation.ctStyles);
    stylesPart.setString(stylesTable.toXmlString());
    if (wbRels.byType(XSSFRelation.relStyles).isEmpty) {
      wbPart.addRelationship(XSSFRelation.relStyles, '/xl/styles.xml');
    }

    // 6. sharedStrings (se houver)
    if (sharedStrings.uniqueCount > 0) {
      final sstPart = package.getPart('/xl/sharedStrings.xml') ??
          package.createPart('/xl/sharedStrings.xml', XSSFRelation.ctSharedStrings);
      sstPart.contentType = XSSFRelation.ctSharedStrings;
      package.contentTypes
          .addOverride('/xl/sharedStrings.xml', XSSFRelation.ctSharedStrings);
      sstPart.setString(sharedStrings.toXmlString());
      if (wbRels.byType(XSSFRelation.relSharedStrings).isEmpty) {
        wbPart.addRelationship(
            XSSFRelation.relSharedStrings, '/xl/sharedStrings.xml');
      }
    }

    // 7. workbook.xml (com os r:id das sheets)
    wbPart.setString(_buildWorkbookXml(sheetRelIds));

    return package.saveToBytes();
  }

  String _buildWorkbookXml(Map<XSSFSheet, String> sheetRelIds) {
    final root = XmlElement('workbook', [
      XmlAttribute('xmlns', XSSFRelation.nsSpreadsheetMl),
      XmlAttribute('xmlns:r', XSSFRelation.nsRelationships),
    ]);
    if (date1904) {
      root.add(XmlElement('workbookPr', [XmlAttribute('date1904', '1')]));
    }
    final sheetsEl = XmlElement('sheets');
    for (var i = 0; i < _sheets.length; i++) {
      final s = _sheets[i];
      sheetsEl.add(XmlElement('sheet', [
        XmlAttribute('name', s.sheetName),
        XmlAttribute('sheetId', '${i + 1}'),
        XmlAttribute('r:id', sheetRelIds[s] ?? 'rId${i + 1}'),
      ]));
    }
    root.add(sheetsEl);
    // recalculo ao abrir (fórmulas nao avaliadas no MVP)
    root.add(XmlElement('calcPr', [XmlAttribute('fullCalcOnLoad', '1')]));

    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }
}

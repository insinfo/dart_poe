// port of org.apache.poi.xssf.streaming.SXSSFWorkbook (subconjunto MVP)
//
// Workbook de streaming para gerar planilhas grandes com memoria limitada.
// Mantem styles/sharedStrings em memoria (pequenos) e descarrega o sheetData
// linha a linha via TempStore. Ver docs/07-performance.md.
library;

import 'dart:typed_data';

import '../../common/store/temp_store.dart';
import '../../common/xml/dom.dart';
import '../../ooxml/opc/opc.dart';
import '../../poifs/crypt/encryption_info.dart';
import '../../poifs/crypt/encryptor.dart';
import '../../poifs/filesystem/poifs_file_system.dart';
import '../model/shared_strings_table.dart';
import '../model/styles_table.dart';
import '../usermodel/xssf_cell_style.dart';
import '../usermodel/xssf_font.dart';
import '../usermodel/xssf_relation.dart';
import 'sxssf_sheet.dart';

const int _defaultWindowSize = 100;

class SXSSFWorkbook {
  final OPCPackage package;
  final SharedStringsTable sharedStrings;
  final StylesTable stylesTable;
  final TempStore tempStore;
  final int rowAccessWindowSize;

  final List<SXSSFSheet> _sheets = [];
  bool date1904 = false;
  int? _defaultDateStyleIndex;

  SXSSFWorkbook._(this.package, this.sharedStrings, this.stylesTable,
      this.tempStore, this.rowAccessWindowSize);

  factory SXSSFWorkbook({int rowAccessWindowSize = _defaultWindowSize}) {
    return SXSSFWorkbook._(
      OPCPackage.create(),
      SharedStringsTable(),
      StylesTable.createDefault(),
      createTempStore(),
      rowAccessWindowSize,
    );
  }

  SXSSFSheet createSheet([String? sheetName]) {
    final name = sheetName ?? 'Sheet${_sheets.length + 1}';
    final idx = _sheets.length + 1;
    final sheet = SXSSFSheet(
        this, name, '/xl/worksheets/sheet$idx.xml', rowAccessWindowSize);
    _sheets.add(sheet);
    return sheet;
  }

  int get numberOfSheets => _sheets.length;
  SXSSFSheet getSheetAt(int index) => _sheets[index];

  XSSFCellStyle createCellStyle() =>
      XSSFCellStyle(stylesTable, stylesTable.createXf());

  XSSFFont createFont() => XSSFFont(FontRecord());

  int createDataFormat(String format) => stylesTable.putNumberFormat(format);

  int get defaultDateStyleIndex {
    final existing = _defaultDateStyleIndex;
    if (existing != null) return existing;
    final style = createCellStyle()..dataFormat = 14;
    _defaultDateStyleIndex = style.index;
    return style.index;
  }

  /// Serializa o workbook para bytes (.xlsx). Assíncrono por causa do
  /// descarregamento (TempStore). Se [password] for fornecida, grava cifrado em contêiner OLE2.
  Future<Uint8List> writeToBytes({String? password}) async {
    package.contentTypes
      ..addDefault('rels',
          'application/vnd.openxmlformats-package.relationships+xml')
      ..addDefault('xml', 'application/xml');

    // workbook part + relacao de pacote
    final wbPart = package.createPart('/xl/workbook.xml', XSSFRelation.ctWorkbook);
    package.contentTypes.addOverride('/xl/workbook.xml', XSSFRelation.ctWorkbook);
    package.addRelationship(
        XSSFRelation.relOfficeDocument, '/xl/workbook.xml',
        id: 'rId1');

    // sheets (streaming)
    final sheetRelIds = <SXSSFSheet, String>{};
    for (final sheet in _sheets) {
      final part =
          package.createPart(sheet.partName, XSSFRelation.ctWorksheet);
      package.contentTypes
          .addOverride(sheet.partName, XSSFRelation.ctWorksheet);
      part.setBytes(await sheet.buildWorksheetBytes());
      final rel =
          wbPart.addRelationship(XSSFRelation.relWorksheet, sheet.partName);
      sheetRelIds[sheet] = rel.id;
    }

    // styles
    final stylesPart =
        package.createPart('/xl/styles.xml', XSSFRelation.ctStyles);
    package.contentTypes.addOverride('/xl/styles.xml', XSSFRelation.ctStyles);
    stylesPart.setString(stylesTable.toXmlString());
    wbPart.addRelationship(XSSFRelation.relStyles, '/xl/styles.xml');

    // sharedStrings
    if (sharedStrings.uniqueCount > 0) {
      final sstPart = package.createPart(
          '/xl/sharedStrings.xml', XSSFRelation.ctSharedStrings);
      package.contentTypes
          .addOverride('/xl/sharedStrings.xml', XSSFRelation.ctSharedStrings);
      sstPart.setString(sharedStrings.toXmlString());
      wbPart.addRelationship(
          XSSFRelation.relSharedStrings, '/xl/sharedStrings.xml');
    }

    wbPart.setString(_buildWorkbookXml(sheetRelIds));

    final bytes = package.saveToBytes();
    tempStore.dispose();
    if (password != null && password.isNotEmpty) {
      final info = EncryptionInfo(EncryptionMode.agile);
      final encryptor = Encryptor.getInstance(info);
      final streams = encryptor.encrypt(bytes, password);
      return POIFSFileSystem.createPackage(streams);
    }
    return bytes;
  }

  String _buildWorkbookXml(Map<SXSSFSheet, String> sheetRelIds) {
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
    root.add(XmlElement('calcPr', [XmlAttribute('fullCalcOnLoad', '1')]));
    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }
}

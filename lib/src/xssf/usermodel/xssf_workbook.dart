// port of org.apache.poi.xssf.usermodel.XSSFWorkbook (subconjunto MVP)
//
// Orquestra o pacote OPC + sheets + sharedStrings + styles. Le e escreve .xlsx.
library;

import 'dart:typed_data';

import '../../common/util/iterables.dart';
import '../../common/xml/dom.dart';
import '../../ooxml/opc/opc.dart';
import '../../poifs/crypt/encryption_info.dart';
import '../../poifs/crypt/encryptor.dart';
import '../../poifs/filesystem/poifs_file_system.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/picture_data.dart';
import '../../ss/usermodel/workbook.dart';
import '../model/shared_strings_table.dart';
import '../model/styles_table.dart';
import 'xssf_cell_style.dart';
import 'xssf_creation_helper.dart';
import 'xssf_font.dart';
import 'xssf_picture_data.dart';
import 'xssf_relation.dart';
import 'xssf_sheet.dart';

class XSSFWorkbook implements Workbook {
  final OPCPackage package;
  final SharedStringsTable sharedStrings;
  final StylesTable stylesTable;

  final List<XSSFSheet> _sheets = [];
  final List<XSSFPictureData> _pictures = [];
  bool date1904 = false;

  int? _defaultDateStyleIndex;

  final List<XmlAttribute> _wbRootAttributes = [];
  final List<XmlNode> _wbUnhandledNodes = [];
  XmlElement? _wbPrElement;

  static const Map<String, int> _workbookTagOrder = {
    'fileVersion': 10,
    'fileSharing': 20,
    'workbookPr': 30,
    'workbookProtection': 40,
    'bookViews': 50,
    'sheets': 60,
    'functionGroups': 70,
    'externalReferences': 80,
    'definedNames': 90,
    'calcPr': 100,
    'oleSize': 110,
    'customWorkbookViews': 120,
    'pivotCaches': 130,
    'smartTagPr': 140,
    'smartTagTypes': 150,
    'webPublishing': 160,
    'fileRecoveryPr': 170,
    'webPublishObjects': 180,
    'extLst': 190,
  };

  XSSFWorkbook._(this.package, this.sharedStrings, this.stylesTable);

  /// Novo workbook vazio.
  factory XSSFWorkbook() {
    final pkg = OPCPackage.create();
    return XSSFWorkbook._(pkg, SharedStringsTable(), StylesTable.createDefault());
  }

  /// Adiciona uma imagem ao pacote OPC e retorna seu indice no workbook.
  int addPicture(Uint8List pictureDataBytes, WorkbookPictureType format) {
    final idx = _pictures.length + 1;
    final partName = '/xl/media/image$idx.${format.extension}';
    final part = package.getPart(partName) ??
        package.createPart(partName, format.mimeType);
    part.contentType = format.mimeType;
    part.setBytes(pictureDataBytes);

    package.contentTypes.addDefault(format.extension, format.mimeType);

    final picData = XSSFPictureData(part, format);
    _pictures.add(picData);
    return _pictures.length - 1;
  }

  List<PictureData> getAllPictures() => List.unmodifiable(_pictures);

  /// Abre um .xlsx a partir de bytes.
  factory XSSFWorkbook.fromBytes(Uint8List bytes) =>
      XSSFWorkbook.fromPackage(OPCPackage.open(bytes));

  /// Abre um .xlsx a partir de um [OPCPackage].
  factory XSSFWorkbook.fromPackage(OPCPackage pkg) {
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

    // 2b. carregar imagens existentes em /xl/media/
    for (final part in pkg.parts) {
      if (part.partName.startsWith('/xl/media/')) {
        final ext = part.partName.split('.').last.toLowerCase();
        final format = switch (ext) {
          'png' => WorkbookPictureType.png,
          'jpeg' || 'jpg' => WorkbookPictureType.jpeg,
          'gif' => WorkbookPictureType.gif,
          'emf' => WorkbookPictureType.emf,
          'wmf' => WorkbookPictureType.wmf,
          'dib' || 'bmp' => WorkbookPictureType.dib,
          _ => null,
        };
        if (format != null) {
          wb._pictures.add(XSSFPictureData(part, format));
        }
      }
    }

    // 3. parse workbook.xml: date1904 + sheets + unhandled nodes.
    final wbDoc = XmlDocument.parse(wbPart.getString()).rootElement;
    wb._wbRootAttributes.clear();
    wb._wbRootAttributes.addAll(wbDoc.attributes.map((a) => a.copy()));

    wb._wbUnhandledNodes.clear();
    for (final child in wbDoc.children) {
      if (child is XmlElement) {
        switch (child.qname) {
          case 'workbookPr':
            final d = child.getAttribute('date1904');
            wb.date1904 = d == '1' || d == 'true';
            wb._wbPrElement = child.copy();
          case 'sheets':
            for (final sheetEl in child.childrenNamed('sheet')) {
              final name = sheetEl.getAttribute('name') ?? 'Sheet';
              final rid = sheetEl.getAttribute('r:id');
              final rel = rid != null ? wbRels.byId(rid) : null;
              final part = rel != null ? wbPart.relatedPart(rel) : null;
              final partName = part?.partName ?? '/xl/worksheets/sheet${wb._sheets.length + 1}.xml';
              final sheet = XSSFSheet(wb, name, partName);
              if (part != null) sheet.loadFrom(part.getString());
              wb._sheets.add(sheet);
            }
          case 'calcPr':
            // gerado dinamicamente
            break;
          default:
            wb._wbUnhandledNodes.add(child.copy());
        }
      } else {
        wb._wbUnhandledNodes.add(child.copy());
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
  XSSFCreationHelper getCreationHelper() => XSSFCreationHelper(this);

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
  Uint8List saveToBytes({String? password, EncryptionMode encryptionMode = EncryptionMode.agile}) {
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
    final pivotCacheRelIds = <int, String>{};
    for (var i = 0; i < _sheets.length; i++) {
      final sheet = _sheets[i];
      final part = package.getPart(sheet.partName) ??
          package.createPart(sheet.partName, XSSFRelation.ctWorksheet);
      part.contentType = XSSFRelation.ctWorksheet;
      package.contentTypes.addOverride(sheet.partName, XSSFRelation.ctWorksheet);

      final drawing = sheet.drawing;
      if (drawing != null) {
        final drawingPart = drawing.drawingPart;
        drawingPart.contentType = XSSFRelation.ctDrawing;
        package.contentTypes.addOverride(drawingPart.partName, XSSFRelation.ctDrawing);
        drawingPart.setString(drawing.toXmlString());

        var rel = part.getRelationships().byType(XSSFRelation.relDrawing).firstOrNull;
        rel ??= part.addRelationship(XSSFRelation.relDrawing, drawingPart.partName);
        sheet.drawingRelId = rel.id;
      }

      final commentsTable = sheet.commentsTable;
      if (commentsTable != null && commentsTable.numberOfComments > 0) {
        final sheetIdx = i + 1;
        final commPartName = '/xl/comments$sheetIdx.xml';
        final commPart = package.getPart(commPartName) ??
            package.createPart(commPartName, XSSFRelation.ctComments);
        commPart.contentType = XSSFRelation.ctComments;
        package.contentTypes.addOverride(commPartName, XSSFRelation.ctComments);
        commPart.setString(commentsTable.toXmlString());

        var rel = part.getRelationships().byType(XSSFRelation.relComments).firstOrNull;
        rel ??= part.addRelationship(XSSFRelation.relComments, commPartName);
      }

      for (final pt in sheet.pivotTables) {
        final ptPart = package.getPart(pt.pivotTablePart.partName) ??
            package.createPart(pt.pivotTablePart.partName, XSSFRelation.ctPivotTable);
        ptPart.contentType = XSSFRelation.ctPivotTable;
        package.contentTypes.addOverride(ptPart.partName, XSSFRelation.ctPivotTable);
        ptPart.setString(pt.toPivotTableXml());

        final cdPart = package.getPart(pt.cacheDefinitionPart.partName) ??
            package.createPart(pt.cacheDefinitionPart.partName, XSSFRelation.ctPivotCacheDefinition);
        cdPart.contentType = XSSFRelation.ctPivotCacheDefinition;
        package.contentTypes.addOverride(cdPart.partName, XSSFRelation.ctPivotCacheDefinition);
        cdPart.setString(pt.toCacheDefinitionXml());

        var rel = part.getRelationships().byType(XSSFRelation.relPivotTable).where((r) => r.target == ptPart.partName).firstOrNull;
        rel ??= part.addRelationship(XSSFRelation.relPivotTable, ptPart.partName);

        var ptRel = ptPart.getRelationships().byType(XSSFRelation.relPivotCacheDefinition).firstOrNull;
        ptRel ??= ptPart.addRelationship(XSSFRelation.relPivotCacheDefinition, cdPart.partName, id: pt.cacheRelId);

        var wbRel = wbRels.byType(XSSFRelation.relPivotCacheDefinition).where((r) => PackagingURIHelper.resolvePartName(wbPart.partName, r.target) == cdPart.partName).firstOrNull;
        wbRel ??= wbPart.addRelationship(XSSFRelation.relPivotCacheDefinition, cdPart.partName);
        pivotCacheRelIds[pt.id] = wbRel.id;
      }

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

    // 7. workbook.xml (com os r:id das sheets e pivotCaches)
    wbPart.setString(_buildWorkbookXml(sheetRelIds, pivotCacheRelIds));

    final plainBytes = package.saveToBytes();
    if (password != null && password.isNotEmpty) {
      final info = EncryptionInfo(encryptionMode);
      final encryptor = Encryptor.getInstance(info);
      final streams = encryptor.encrypt(plainBytes, password);
      return POIFSFileSystem.createPackage(streams);
    }
    return plainBytes;
  }

  String _buildWorkbookXml(Map<XSSFSheet, String> sheetRelIds, [Map<int, String> pivotCacheRelIds = const {}]) {
    final attrs = _wbRootAttributes.isNotEmpty
        ? _wbRootAttributes.map((a) => a.copy()).toList()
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
    for (final node in _wbUnhandledNodes) {
      children.add(node.copy());
    }

    final wbPr = _wbPrElement?.copy() ?? XmlElement('workbookPr');
    if (date1904) {
      wbPr.setAttribute('date1904', '1');
    } else {
      wbPr.removeAttribute('date1904');
    }
    if (wbPr.attributes.isNotEmpty || wbPr.children.isNotEmpty) {
      children.add(wbPr);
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
    children.add(sheetsEl);

    // recalculo ao abrir
    children.add(XmlElement('calcPr', [XmlAttribute('fullCalcOnLoad', '1')]));

    if (pivotCacheRelIds.isNotEmpty) {
      final pivotCachesEl = XmlElement('pivotCaches');
      for (final entry in pivotCacheRelIds.entries) {
        pivotCachesEl.add(XmlElement('pivotCache', [
          XmlAttribute('cacheId', '${entry.key}'),
          XmlAttribute('r:id', entry.value),
        ]));
      }
      children.add(pivotCachesEl);
    }

    final elementList = children.whereType<XmlElement>().toList();
    final nonElements = children.where((n) => n is! XmlElement).toList();

    elementList.sort((a, b) {
      final orderA = _workbookTagOrder[a.qname] ?? 999;
      final orderB = _workbookTagOrder[b.qname] ?? 999;
      return orderA.compareTo(orderB);
    });

    final root = XmlElement('workbook', attrs, [...nonElements, ...elementList]);

    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }
}

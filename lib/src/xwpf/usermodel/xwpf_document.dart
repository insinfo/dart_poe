// Port of org.apache.poi.xwpf.usermodel.XWPFDocument
library;

import 'dart:typed_data';
import '../../common/xml/dom.dart';
import '../../ooxml/opc/opc_package.dart';
import '../../ooxml/opc/package_part.dart';
import 'xwpf_paragraph.dart';
import 'xwpf_relation.dart';
import 'xwpf_table.dart';

class XWPFDocument {
  final OPCPackage package;
  final List<dynamic> _bodyElements = []; // XWPFParagraph ou XWPFTable

  XWPFDocument._(this.package);

  /// Cria um novo documento Word (.docx) vazio.
  factory XWPFDocument() {
    final pkg = OPCPackage.create();
    return XWPFDocument._(pkg);
  }

  /// Abre um documento Word (.docx) a partir de bytes.
  factory XWPFDocument.fromBytes(Uint8List bytes) {
    final pkg = OPCPackage.open(bytes);
    return XWPFDocument.fromPackage(pkg);
  }

  /// Abre um documento Word (.docx) a partir de um [OPCPackage].
  factory XWPFDocument.fromPackage(OPCPackage pkg) {
    final doc = XWPFDocument._(pkg);

    // 1. Localizar parte document.xml
    PackagePart? docPart;
    final rel = pkg
        .getRelationships()
        .byType(XWPFRelation.relDocument)
        .firstOrNull;
    if (rel != null) {
      docPart = pkg.relatedPart(rel);
    }
    docPart ??= pkg.getPart('/word/document.xml') ??
        pkg.parts.where((p) => p.partName.endsWith('document.xml')).firstOrNull;

    if (docPart == null) {
      throw const FormatException('Documento DOCX inválido: document.xml ausente.');
    }

    // 2. Parse do conteúdo
    final xmlDoc = XmlDocument.parse(docPart.getString());
    final root = xmlDoc.rootElement;
    final body = root.firstChildNamed('w:body') ?? root.firstChildNamed('body');
    if (body != null) {
      for (final child in body.children) {
        if (child is XmlElement) {
          final tag = child.qname;
          if (tag == 'w:p' || tag == 'p') {
            doc._bodyElements.add(XWPFParagraph.fromXml(child));
          } else if (tag == 'w:tbl' || tag == 'tbl') {
            doc._bodyElements.add(XWPFTable.fromXml(child));
          }
        }
      }
    }

    return doc;
  }

  List<dynamic> get bodyElements => List.unmodifiable(_bodyElements);

  List<XWPFParagraph> get paragraphs =>
      _bodyElements.whereType<XWPFParagraph>().toList();

  List<XWPFTable> get tables =>
      _bodyElements.whereType<XWPFTable>().toList();

  XWPFParagraph createParagraph() {
    final p = XWPFParagraph();
    _bodyElements.add(p);
    return p;
  }

  XWPFTable createTable([int rows = 1, int cols = 1]) {
    final tbl = XWPFTable();
    for (var r = 0; r < rows; r++) {
      final row = tbl.createRow();
      for (var c = 0; c < cols; c++) {
        row.createCell();
      }
    }
    _bodyElements.add(tbl);
    return tbl;
  }

  String get text => paragraphs.map((p) => p.text).join('\n');

  Uint8List saveToBytes() {
    // 1. Content Types
    package.contentTypes
      ..addDefault('rels',
          'application/vnd.openxmlformats-package.relationships+xml')
      ..addDefault('xml', 'application/xml');

    const docPartName = '/word/document.xml';
    final docPart = package.getPart(docPartName) ??
        package.createPart(docPartName, XWPFRelation.ctDocument);
    docPart.contentType = XWPFRelation.ctDocument;
    package.contentTypes.addOverride(docPartName, XWPFRelation.ctDocument);

    // 2. Relação package -> document.xml
    if (package
        .getRelationships()
        .byType(XWPFRelation.relDocument)
        .isEmpty) {
      package.addRelationship(
        XWPFRelation.relDocument,
        docPartName,
        id: 'rId1',
      );
    }

    // 3. Serializar document.xml
    final bodyChildren = <XmlNode>[];
    for (final el in _bodyElements) {
      if (el is XWPFParagraph) {
        bodyChildren.add(el.toXmlNode());
      } else if (el is XWPFTable) {
        bodyChildren.add(el.toXmlNode());
      }
    }

    // Seção padrão (A4 com margens padrão de 1 polegada)
    bodyChildren.add(XmlElement('w:sectPr', const [], [
      XmlElement('w:pgSz', [
        XmlAttribute('w:w', '11906'),
        XmlAttribute('w:h', '16838'),
      ]),
      XmlElement('w:pgMar', [
        XmlAttribute('w:top', '1440'),
        XmlAttribute('w:right', '1440'),
        XmlAttribute('w:bottom', '1440'),
        XmlAttribute('w:left', '1440'),
        XmlAttribute('w:header', '720'),
        XmlAttribute('w:footer', '720'),
        XmlAttribute('w:gutter', '0'),
      ]),
    ]));

    final root = XmlElement('w:document', [
      XmlAttribute('xmlns:w', XWPFRelation.nsWordprocessingMl),
      XmlAttribute('xmlns:r', XWPFRelation.nsRelationships),
    ], [
      XmlElement('w:body', const [], bodyChildren),
    ]);

    final xmlDoc = XmlDocument(
      declaration: XmlDeclaration(
        version: '1.0',
        encoding: 'UTF-8',
        standalone: 'yes',
      ),
      children: [root],
    );

    docPart.setString(xmlDoc.toXmlString());

    return package.saveToBytes();
  }
}

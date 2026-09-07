// Port of org.apache.poi.xslf.usermodel.XMLSlideShow
library;

import 'dart:typed_data';
import '../../common/xml/dom.dart';
import '../../ooxml/opc/opc_package.dart';
import '../../ooxml/opc/package_part.dart';
import '../../ooxml/opc/packaging_uri_helper.dart';
import 'xslf_relation.dart';
import 'xslf_slide.dart';

class XMLSlideShow {
  final OPCPackage package;
  final List<XSLFSlide> _slides = [];
  double pageWidth = 960; // 16:9 widescreen (pontos)
  double pageHeight = 540;

  XMLSlideShow._(this.package);

  /// Cria uma nova apresentação PowerPoint (.pptx) vazia.
  factory XMLSlideShow() {
    final pkg = OPCPackage.create();
    return XMLSlideShow._(pkg);
  }

  /// Abre uma apresentação PowerPoint (.pptx) a partir de bytes.
  factory XMLSlideShow.fromBytes(Uint8List bytes) {
    final pkg = OPCPackage.open(bytes);
    return XMLSlideShow.fromPackage(pkg);
  }

  /// Abre uma apresentação PowerPoint (.pptx) a partir de um [OPCPackage].
  factory XMLSlideShow.fromPackage(OPCPackage pkg) {
    final ppt = XMLSlideShow._(pkg);

    // 1. Localizar parte presentation.xml
    PackagePart? presPart;
    final rel = pkg
        .getRelationships()
        .byType(XSLFRelation.relPresentation)
        .firstOrNull;
    if (rel != null) {
      presPart = pkg.relatedPart(rel);
    }
    presPart ??= pkg.getPart('/ppt/presentation.xml') ??
        pkg.parts.where((p) => p.partName.endsWith('presentation.xml')).firstOrNull;

    if (presPart == null) {
      throw const FormatException('Apresentação PPTX inválida: presentation.xml ausente.');
    }

    // 2. Parse de dimensões e slides
    final xmlDoc = XmlDocument.parse(presPart.getString());
    final root = xmlDoc.rootElement;

    final sldSz = root.descendantsNamed('p:sldSz').firstOrNull ??
        root.descendantsNamed('sldSz').firstOrNull;
    if (sldSz != null) {
      final cx = double.tryParse(sldSz.getAttribute('cx') ?? '');
      final cy = double.tryParse(sldSz.getAttribute('cy') ?? '');
      if (cx != null) ppt.pageWidth = cx / 12700;
      if (cy != null) ppt.pageHeight = cy / 12700;
    }

    final presRels = presPart.getRelationships();
    final sldIdLst = root.descendantsNamed('p:sldIdLst').firstOrNull ??
        root.descendantsNamed('sldIdLst').firstOrNull;
    if (sldIdLst != null) {
      var slideNum = 1;
      for (final sldId in sldIdLst.childrenNamed('p:sldId')) {
        final rId = sldId.getAttribute('r:id');
        if (rId != null) {
          final relEntry = presRels.byId(rId);
          if (relEntry != null) {
            final fullPartName = PackagingURIHelper.resolvePartName(
              presPart.partName,
              relEntry.target,
            );
            final sPart = pkg.getPart(fullPartName);
            if (sPart != null) {
              final slide = XSLFSlide.fromXml(
                sPart.getString(),
                slideNum++,
                fullPartName,
              );
              ppt._slides.add(slide);
            }
          }
        }
      }
    }

    return ppt;
  }

  List<XSLFSlide> get slides => List.unmodifiable(_slides);

  void setPageSize(double width, double height) {
    pageWidth = width;
    pageHeight = height;
  }

  XSLFSlide createSlide() {
    final nextNum = _slides.length + 1;
    final partName = '/ppt/slides/slide$nextNum.xml';
    final slide = XSLFSlide(
      slideNumber: nextNum,
      partName: partName,
    );
    _slides.add(slide);
    return slide;
  }

  Uint8List saveToBytes() {
    // 1. Content Types
    package.contentTypes
      ..addDefault('rels',
          'application/vnd.openxmlformats-package.relationships+xml')
      ..addDefault('xml', 'application/xml');

    const presPartName = '/ppt/presentation.xml';
    final presPart = package.getPart(presPartName) ??
        package.createPart(presPartName, XSLFRelation.ctPresentation);
    presPart.contentType = XSLFRelation.ctPresentation;
    package.contentTypes.addOverride(presPartName, XSLFRelation.ctPresentation);

    // 2. Relação package -> presentation.xml
    if (package
        .getRelationships()
        .byType(XSLFRelation.relPresentation)
        .isEmpty) {
      package.addRelationship(
        XSLFRelation.relPresentation,
        presPartName,
        id: 'rId1',
      );
    }

    // 3. Serializar slides e relações
    final sldIdChildren = <XmlNode>[];
    final presRels = presPart.getRelationships();

    for (var i = 0; i < _slides.length; i++) {
      final s = _slides[i];
      final sPart = package.getPart(s.partName) ??
          package.createPart(s.partName, XSLFRelation.ctSlide);
      sPart.contentType = XSLFRelation.ctSlide;
      package.contentTypes.addOverride(s.partName, XSLFRelation.ctSlide);
      sPart.setString(s.toXmlString());

      var rel = presRels
          .byType(XSLFRelation.relSlide)
          .where((r) =>
              PackagingURIHelper.resolvePartName(presPart.partName, r.target) ==
              s.partName)
          .firstOrNull;
      rel ??= presPart.addRelationship(XSLFRelation.relSlide, s.partName);

      sldIdChildren.add(XmlElement('p:sldId', [
        XmlAttribute('id', '${256 + i}'),
        XmlAttribute('r:id', rel.id),
      ]));
    }

    // 4. Montar presentation.xml
    final cx = (pageWidth * 12700).round();
    final cy = (pageHeight * 12700).round();

    final root = XmlElement('p:presentation', [
      XmlAttribute('xmlns:a', XSLFRelation.nsDrawingMl),
      XmlAttribute('xmlns:r', XSLFRelation.nsRelationships),
      XmlAttribute('xmlns:p', XSLFRelation.nsPresentationMl),
    ], [
      XmlElement('p:sldMasterIdLst'),
      XmlElement('p:sldIdLst', const [], sldIdChildren),
      XmlElement('p:sldSz', [
        XmlAttribute('cx', '$cx'),
        XmlAttribute('cy', '$cy'),
      ]),
      XmlElement('p:notesSz', [
        XmlAttribute('cx', '6858000'),
        XmlAttribute('cy', '9144000'),
      ]),
    ]);

    final doc = XmlDocument(
      declaration: XmlDeclaration(
        version: '1.0',
        encoding: 'UTF-8',
        standalone: 'yes',
      ),
      children: [root],
    );

    presPart.setString(doc.toXmlString());

    return package.saveToBytes();
  }
}

// Port of org.apache.poi.xdgf.usermodel.XmlVisioDocument
// Visio .vsdx (OOXML) format reader via OPC/ZIP
library;


import 'dart:typed_data';

import '../ooxml/opc/opc_package.dart';
import '../common/xml/dom.dart';

/// A page in a Visio .vsdx diagram.
class XDGFPage {
  final int pageNumber;
  final String name;
  final List<XDGFShape> shapes;

  XDGFPage({
    required this.pageNumber,
    required this.name,
    List<XDGFShape>? shapes,
  }) : shapes = shapes ?? [];

  /// Full text of all shapes on this page.
  String get text =>
      shapes.map((s) => s.text).where((t) => t.isNotEmpty).join('\n');
}

/// A shape in a Visio .vsdx page.
class XDGFShape {
  final int id;
  final String? name;
  final String text;

  XDGFShape({
    required this.id,
    this.name,
    this.text = '',
  });
}

/// Visio .vsdx (OOXML) document reader.
/// Reads OPC ZIP containers with /visio/document.xml and /visio/pages/page{N}.xml.
class XmlVisioDocument {
  late final List<XDGFPage> _pages;
  late final String? _title;

  XmlVisioDocument._();

  factory XmlVisioDocument.fromBytes(Uint8List bytes) {
    final doc = XmlVisioDocument._();
    doc._parse(bytes);
    return doc;
  }

  /// Pages in the diagram.
  List<XDGFPage> get pages => List.unmodifiable(_pages);

  /// Number of pages.
  int get pageCount => _pages.length;

  /// Document title (if available).
  String? get title => _title;

  void _parse(Uint8List bytes) {
    final pkg = OPCPackage.open(bytes);
    _title = null;

    // Parse pages.xml to get page list
    final pagesXmlPart = pkg.getPart('/visio/pages/pages.xml');
    if (pagesXmlPart == null) {
      _pages = [];
      return;
    }

    final pagesXml = pagesXmlPart.getString();
    final pagesDoc = XmlDocument.parse(pagesXml);

    // Find all <Page> elements (may have namespace prefix)
    final pageElements = pagesDoc.rootElement.descendants
        .where((e) => e.localName == 'Page')
        .toList();

    _pages = [];
    for (var i = 0; i < pageElements.length; i++) {
      final pageElem = pageElements[i];
      final pageName = (pageElem.getAttribute('Name') ??
          pageElem.getAttribute('NameU') ??
          'Page-${i + 1}');
      final pageId =
          int.tryParse(pageElem.getAttribute('ID') ?? '') ?? (i + 1);

      // Try to read the corresponding page{N}.xml
      final pagePart = pkg.getPart('/visio/pages/page${i + 1}.xml');
      final shapes = <XDGFShape>[];

      if (pagePart != null) {
        try {
          final pageXml = pagePart.getString();
          final pageDoc = XmlDocument.parse(pageXml);

          // Find all <Shape> elements and extract text
          for (final shapeElem in pageDoc.rootElement.descendants
              .where((e) => e.localName == 'Shape')) {
            final shapeId =
                int.tryParse(shapeElem.getAttribute('ID') ?? '') ?? 0;
            final shapeName =
                shapeElem.getAttribute('Name') ?? shapeElem.getAttribute('NameU');

            // Extract text from <Text> child element
            final textElems = shapeElem.childElements
                .where((e) => e.localName == 'Text');
            final text = textElems.isNotEmpty ? textElems.first.text.trim() : '';

            shapes.add(XDGFShape(
              id: shapeId,
              name: shapeName,
              text: text,
            ));
          }
        } catch (_) {
          // Skip pages that can't be parsed
        }
      }

      _pages.add(XDGFPage(
        pageNumber: pageId,
        name: pageName,
        shapes: shapes,
      ));
    }
  }
}

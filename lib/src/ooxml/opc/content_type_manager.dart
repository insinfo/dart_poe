// port of org.apache.poi.openxml4j.opc.internal.ContentTypeManager /
// ZipContentTypeManager (subconjunto)
//
// Gerencia o '[Content_Types].xml': mapeia extensoes (Default) e nomes de parte
// (Override) para content types MIME.
library;

import '../../common/xml/dom.dart';
import 'packaging_uri_helper.dart';

class ContentTypeManager {
  static const String contentTypesPartName = '[Content_Types].xml';
  static const String _ctNs =
      'http://schemas.openxmlformats.org/package/2006/content-types';

  final Map<String, String> _defaults = {}; // extensao(lower) -> content type
  final Map<String, String> _overrides = {}; // partName(absoluto) -> content type

  ContentTypeManager();

  Map<String, String> get defaults => Map.unmodifiable(_defaults);
  Map<String, String> get overrides => Map.unmodifiable(_overrides);

  void addDefault(String extension, String contentType) =>
      _defaults[extension.toLowerCase()] = contentType;

  void addOverride(String partName, String contentType) =>
      _overrides[PackagingURIHelper.normalizePartName(partName)] = contentType;

  /// Content type de uma parte (override tem precedencia sobre default).
  String? getContentType(String partName) {
    final n = PackagingURIHelper.normalizePartName(partName);
    final o = _overrides[n];
    if (o != null) return o;
    return _defaults[PackagingURIHelper.extension(n)];
  }

  factory ContentTypeManager.parse(String xml) {
    final m = ContentTypeManager();
    final doc = XmlDocument.parse(xml);
    for (final el in doc.rootElement.childElements) {
      switch (el.localName) {
        case 'Default':
          final ext = el.getAttribute('Extension');
          final ct = el.getAttribute('ContentType');
          if (ext != null && ct != null) m.addDefault(ext, ct);
          break;
        case 'Override':
          final pn = el.getAttribute('PartName');
          final ct = el.getAttribute('ContentType');
          if (pn != null && ct != null) m.addOverride(pn, ct);
          break;
      }
    }
    return m;
  }

  String toXmlString() {
    final root = XmlElement('Types', [XmlAttribute('xmlns', _ctNs)]);
    final exts = _defaults.keys.toList()..sort();
    for (final ext in exts) {
      root.add(XmlElement('Default', [
        XmlAttribute('Extension', ext),
        XmlAttribute('ContentType', _defaults[ext]!),
      ]));
    }
    final parts = _overrides.keys.toList()..sort();
    for (final pn in parts) {
      root.add(XmlElement('Override', [
        XmlAttribute('PartName', pn),
        XmlAttribute('ContentType', _overrides[pn]!),
      ]));
    }
    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }
}

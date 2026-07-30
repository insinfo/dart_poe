// port of org.apache.poi.openxml4j.opc.PackageRelationship / TargetMode /
// PackageRelationshipCollection (subconjunto)
//
// Uma relacao liga uma parte de origem a um alvo (outra parte, ou externo),
// com um Id e um Type (URI). Serializada em '_rels/<parte>.rels'.
library;

import '../../common/xml/dom.dart';
import 'packaging_uri_helper.dart';

enum TargetMode { internal, external }

class PackageRelationship {
  final String id;
  final String relationshipType;
  final String target; // como aparece no .rels (relativo p/ internal)
  final TargetMode targetMode;

  PackageRelationship(this.id, this.relationshipType, this.target,
      {this.targetMode = TargetMode.internal});

  @override
  String toString() =>
      'PackageRelationship[$id -> $target ($relationshipType)]';
}

/// Colecao de relacoes de uma parte (ou da raiz do pacote).
class PackageRelationshipCollection {
  static const String _relsNs =
      'http://schemas.openxmlformats.org/package/2006/relationships';

  /// A parte de origem (nome de parte da qual as relacoes partem). '/' p/ raiz.
  final String sourcePartName;
  final List<PackageRelationship> _relationships = [];
  int _nextId = 1;

  PackageRelationshipCollection(this.sourcePartName);

  List<PackageRelationship> get all =>
      List<PackageRelationship>.unmodifiable(_relationships);

  bool get isEmpty => _relationships.isEmpty;

  PackageRelationship? byId(String id) {
    for (final r in _relationships) {
      if (r.id == id) return r;
    }
    return null;
  }

  Iterable<PackageRelationship> byType(String type) =>
      _relationships.where((r) => r.relationshipType == type);

  /// Resolve o nome de parte absoluto do alvo de uma relacao interna.
  String resolveTarget(PackageRelationship rel) =>
      PackagingURIHelper.resolvePartName(sourcePartName, rel.target);

  PackageRelationship add(String type, String target,
      {TargetMode mode = TargetMode.internal, String? id}) {
    final rid = id ?? _allocId();
    final rel = PackageRelationship(rid, type, target, targetMode: mode);
    _relationships.add(rel);
    return rel;
  }

  String _allocId() {
    var id = 'rId$_nextId';
    while (byId(id) != null) {
      _nextId++;
      id = 'rId$_nextId';
    }
    _nextId++;
    return id;
  }

  /// Faz o parse do XML de um '_rels/*.rels'.
  factory PackageRelationshipCollection.parse(
      String sourcePartName, String xml) {
    final col = PackageRelationshipCollection(sourcePartName);
    final doc = XmlDocument.parse(xml);
    for (final el in doc.rootElement.childElements) {
      if (el.localName != 'Relationship') continue;
      final id = el.getAttribute('Id') ?? col._allocId();
      final type = el.getAttribute('Type') ?? '';
      final target = el.getAttribute('Target') ?? '';
      final modeAttr = el.getAttribute('TargetMode');
      final mode =
          modeAttr == 'External' ? TargetMode.external : TargetMode.internal;
      col._relationships.add(PackageRelationship(id, type, target, targetMode: mode));
      // mantem _nextId a frente de ids numericos existentes
      if (id.startsWith('rId')) {
        final n = int.tryParse(id.substring(3));
        if (n != null && n >= col._nextId) col._nextId = n + 1;
      }
    }
    return col;
  }

  /// Serializa para o XML de '_rels/*.rels'.
  String toXmlString() {
    final root = XmlElement('Relationships', [XmlAttribute('xmlns', _relsNs)]);
    for (final r in _relationships) {
      final el = XmlElement('Relationship', [
        XmlAttribute('Id', r.id),
        XmlAttribute('Type', r.relationshipType),
        XmlAttribute('Target', r.target),
      ]);
      if (r.targetMode == TargetMode.external) {
        el.setAttribute('TargetMode', 'External');
      }
      root.add(el);
    }
    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }
}

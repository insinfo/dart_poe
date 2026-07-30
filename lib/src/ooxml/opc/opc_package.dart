// port of org.apache.poi.openxml4j.opc.OPCPackage / ZipPackage (subconjunto)
//
// Pacote OPC respaldado por um ZipArchive (preservacao byte-a-byte das partes
// intocadas). Base do XLSX. Ver docs/03-mapa-poi.md §caminho minimo.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../common/zip/zip_archive.dart';
import 'content_type_manager.dart';
import 'package_part.dart';
import 'package_relationship.dart';
import 'packaging_uri_helper.dart';

class OPCPackage {
  final ZipArchive archive;
  final ContentTypeManager contentTypes;
  final Map<String, PackagePart> _parts = {};

  /// Relacoes de nivel de pacote (raiz '/').
  PackageRelationshipCollection? _rootRels;
  bool _rootRelsDirty = false;

  OPCPackage._(this.archive, this.contentTypes);

  /// Abre um pacote existente a partir de bytes (.xlsx).
  factory OPCPackage.open(Uint8List bytes) {
    final archive = ZipArchive.decodeBytes(bytes);
    final ctXml = archive.readString(ContentTypeManager.contentTypesPartName);
    if (ctXml == null) {
      throw const FormatException(
          'Pacote OPC invalido: [Content_Types].xml ausente.');
    }
    final ctm = ContentTypeManager.parse(ctXml);
    final pkg = OPCPackage._(archive, ctm);
    pkg._buildParts();
    return pkg;
  }

  /// Cria um pacote OPC vazio (novo workbook).
  factory OPCPackage.create() {
    final ctm = ContentTypeManager()
      ..addDefault('rels',
          'application/vnd.openxmlformats-package.relationships+xml')
      ..addDefault('xml', 'application/xml');
    return OPCPackage._(ZipArchive(), ctm);
  }

  void _buildParts() {
    for (final name in archive.entryNames) {
      if (name == ContentTypeManager.contentTypesPartName) continue;
      if (name.contains('_rels/')) continue; // rels sao carregadas via parte-mae
      final partName = PackagingURIHelper.normalizePartName(name);
      final ct = contentTypes.getContentType(partName);
      _parts[partName] = PackagePart(this, partName, ct ?? '');
    }
  }

  Iterable<PackagePart> get parts => _parts.values;

  PackagePart? getPart(String partName) =>
      _parts[PackagingURIHelper.normalizePartName(partName)];

  List<PackagePart> getPartsByContentType(String contentType) =>
      _parts.values.where((p) => p.contentType == contentType).toList();

  /// Cria (ou substitui) uma parte com [contentType] e conteudo inicial.
  PackagePart createPart(String partName, String contentType,
      [List<int>? content]) {
    final n = PackagingURIHelper.normalizePartName(partName);
    final ext = PackagingURIHelper.extension(n);
    // registra o content type: default por extensao quando possivel, senao override.
    if (contentTypes.defaults[ext] != contentType) {
      contentTypes.addOverride(n, contentType);
    }
    final part = PackagePart(this, n, contentType);
    _parts[n] = part;
    if (content != null) part.setBytes(content);
    return part;
  }

  // ---- relacoes de nivel de pacote ----

  PackageRelationshipCollection getRelationships() {
    var rels = _rootRels;
    if (rels != null) return rels;
    final xml = archive.readString('_rels/.rels');
    rels = xml != null
        ? PackageRelationshipCollection.parse('/', xml)
        : PackageRelationshipCollection('/');
    _rootRels = rels;
    return rels;
  }

  PackageRelationship addRelationship(String type, String targetPartName,
      {TargetMode mode = TargetMode.internal, String? id}) {
    final rels = getRelationships();
    final target = mode == TargetMode.internal
        ? PackagingURIHelper.relativizeTargetName('/', targetPartName)
        : targetPartName;
    final rel = rels.add(type, target, mode: mode, id: id);
    _rootRelsDirty = true;
    return rel;
  }

  /// Parte-alvo de uma relacao de pacote.
  PackagePart? relatedPart(PackageRelationship rel) {
    final target = PackagingURIHelper.resolvePartName('/', rel.target);
    return getPart(target);
  }

  /// Serializa o pacote para bytes (.xlsx).
  Uint8List saveToBytes() {
    // 1. content types
    archive.setFile(ContentTypeManager.contentTypesPartName,
        utf8.encode(contentTypes.toXmlString()));
    // 2. rels de pacote
    if (_rootRelsDirty) {
      final rels = _rootRels;
      if (rels != null && !rels.isEmpty) {
        archive.setFile('_rels/.rels', utf8.encode(rels.toXmlString()));
      }
      _rootRelsDirty = false;
    }
    // 3. rels de cada parte modificada
    for (final p in _parts.values) {
      p.flushRelationships();
    }
    return archive.encode();
  }
}

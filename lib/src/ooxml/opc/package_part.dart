// port of org.apache.poi.openxml4j.opc.PackagePart / ZipPackagePart (subconjunto)
//
// Uma parte = um "arquivo" dentro do pacote (ZIP), com nome absoluto, content
// type e bytes. Guarda suas relacoes ('_rels/<parte>.rels') sob demanda.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'opc_package.dart';
import 'package_relationship.dart';
import 'packaging_uri_helper.dart';

class PackagePart {
  final OPCPackage package;

  /// Nome absoluto da parte (ex.: '/xl/workbook.xml').
  final String partName;
  String contentType;

  PackageRelationshipCollection? _rels;
  bool _relsDirty = false;

  PackagePart(this.package, this.partName, this.contentType);

  /// Caminho da entrada ZIP correspondente (sem '/' inicial).
  String get zipPath =>
      partName.startsWith('/') ? partName.substring(1) : partName;

  Uint8List getBytes() {
    final b = package.archive.readBytes(zipPath);
    if (b == null) {
      throw StateError('Parte sem conteudo: $partName');
    }
    return b;
  }

  String getString() => utf8.decode(_stripBom(getBytes()));

  void setBytes(List<int> bytes) => package.archive.setFile(zipPath, bytes);

  void setString(String xml) => setBytes(utf8.encode(xml));

  /// Relacoes desta parte (carregadas do '.rels' sob demanda).
  PackageRelationshipCollection getRelationships() {
    var rels = _rels;
    if (rels != null) return rels;
    final relsPath = PackagingURIHelper.relationshipPartName(partName);
    final zipRelsPath =
        relsPath.startsWith('/') ? relsPath.substring(1) : relsPath;
    final xml = package.archive.readString(zipRelsPath);
    rels = xml != null
        ? PackageRelationshipCollection.parse(partName, xml)
        : PackageRelationshipCollection(partName);
    _rels = rels;
    return rels;
  }

  PackageRelationship addRelationship(String type, String targetPartName,
      {TargetMode mode = TargetMode.internal, String? id}) {
    final rels = getRelationships();
    final target = mode == TargetMode.internal
        ? PackagingURIHelper.relativizeTargetName(partName, targetPartName)
        : targetPartName;
    final rel = rels.add(type, target, mode: mode, id: id);
    _relsDirty = true;
    return rel;
  }

  /// Parte-alvo de uma relacao interna.
  PackagePart? relatedPart(PackageRelationship rel) {
    if (rel.targetMode == TargetMode.external) return null;
    final target = getRelationships().resolveTarget(rel);
    return package.getPart(target);
  }

  /// Grava o '.rels' de volta no ZIP se houve modificacao.
  void flushRelationships() {
    if (!_relsDirty) return;
    final rels = _rels;
    if (rels == null || rels.isEmpty) return;
    final relsPath = PackagingURIHelper.relationshipPartName(partName);
    final zipRelsPath =
        relsPath.startsWith('/') ? relsPath.substring(1) : relsPath;
    package.archive.setFile(zipRelsPath, utf8.encode(rels.toXmlString()));
    _relsDirty = false;
  }

  static Uint8List _stripBom(Uint8List b) {
    if (b.length >= 3 && b[0] == 0xef && b[1] == 0xbb && b[2] == 0xbf) {
      return Uint8List.sublistView(b, 3);
    }
    return b;
  }
}

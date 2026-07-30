// port of org.apache.poi.openxml4j.opc.PackagingURIHelper (subconjunto)
//
// Normalizacao de nomes de parte e resolucao de alvos relativos de relacoes.
// Nomes de parte sao sempre absolutos, iniciados por '/', ex.: '/xl/workbook.xml'.
library;

class PackagingURIHelper {
  PackagingURIHelper._();

  /// Nome da parte raiz das relacoes de pacote.
  static const String packageRelationshipsRootName = '/_rels/.rels';

  /// Normaliza para nome de parte absoluto com '/' inicial e sem './'.
  static String normalizePartName(String name) {
    var n = name.replaceAll('\\', '/');
    if (!n.startsWith('/')) n = '/$n';
    return _collapse(n);
  }

  /// Caminho da parte de relacoes de uma dada parte.
  /// '/xl/workbook.xml' -> '/xl/_rels/workbook.xml.rels'
  /// '/' (raiz)         -> '/_rels/.rels'
  static String relationshipPartName(String partName) {
    if (partName == '/' || partName.isEmpty) {
      return packageRelationshipsRootName;
    }
    final n = normalizePartName(partName);
    final slash = n.lastIndexOf('/');
    final dir = n.substring(0, slash); // sem barra final
    final file = n.substring(slash + 1);
    return '$dir/_rels/$file.rels';
  }

  /// Resolve um [target] (possivelmente relativo) contra a parte de origem
  /// [sourcePartName]. Alvos que ja comecam com '/' sao absolutos.
  static String resolvePartName(String sourcePartName, String target) {
    var t = target.replaceAll('\\', '/');
    // remove fragmento/anchor se houver
    final hash = t.indexOf('#');
    if (hash >= 0) t = t.substring(0, hash);

    if (t.startsWith('/')) return _collapse(t);

    final src = normalizePartName(sourcePartName);
    final slash = src.lastIndexOf('/');
    final baseDir = src.substring(0, slash); // ex.: '/xl'
    return _collapse('$baseDir/$t');
  }

  /// Torna [targetPartName] relativo a [sourcePartName] (para gravar em .rels).
  static String relativizeTargetName(String sourcePartName, String targetPartName) {
    final src = normalizePartName(sourcePartName);
    final tgt = normalizePartName(targetPartName);
    final srcParts = src.split('/')..removeLast(); // remove nome do arquivo
    final tgtParts = tgt.split('/');
    // encontra prefixo comum
    var i = 0;
    while (i < srcParts.length - 0 &&
        i < tgtParts.length - 1 &&
        i < srcParts.length &&
        srcParts[i] == tgtParts[i]) {
      i++;
    }
    final up = srcParts.length - i;
    final sb = StringBuffer();
    for (var k = 0; k < up; k++) {
      sb.write('../');
    }
    sb.write(tgtParts.sublist(i).join('/'));
    final rel = sb.toString();
    return rel.isEmpty ? tgtParts.last : rel;
  }

  static String _collapse(String path) {
    final parts = path.split('/');
    final out = <String>[];
    for (final p in parts) {
      if (p == '' || p == '.') continue;
      if (p == '..') {
        if (out.isNotEmpty) out.removeLast();
        continue;
      }
      out.add(p);
    }
    return '/${out.join('/')}';
  }

  /// Extensao (minuscula, sem ponto) de um nome de parte, ou ''.
  static String extension(String partName) {
    final slash = partName.lastIndexOf('/');
    final dot = partName.lastIndexOf('.');
    if (dot <= slash) return '';
    return partName.substring(dot + 1).toLowerCase();
  }
}

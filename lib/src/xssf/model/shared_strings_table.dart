// port of org.apache.poi.xssf.model.SharedStringsTable (subconjunto MVP)
//
// Tabela de strings compartilhadas (sharedStrings.xml). Deduplica textos: cada
// string unica vira um indice reaproveitado pelas celulas (t="s").
library;

import '../../common/xml/dom.dart';
import '../../common/xml/serializer.dart';

const String _mainNs =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

class SharedStringsTable {
  final List<String> _strings = [];
  final Map<String, int> _index = {};
  int _count = 0; // total de referencias (inclui repeticoes)

  SharedStringsTable();

  List<String> get strings => List.unmodifiable(_strings);
  int get uniqueCount => _strings.length;
  int get count => _count;

  String getStringAt(int idx) => _strings[idx];

  /// Adiciona [s] (ou reaproveita) e retorna seu indice. Incrementa a contagem
  /// total de referencias.
  int addString(String s) {
    _count++;
    final existing = _index[s];
    if (existing != null) return existing;
    final idx = _strings.length;
    _strings.add(s);
    _index[s] = idx;
    return idx;
  }

  factory SharedStringsTable.parse(String xml) {
    final table = SharedStringsTable();
    final root = XmlDocument.parse(xml).rootElement;
    for (final si in root.childrenNamed('si')) {
      table._strings.add(_readSi(si));
    }
    for (var i = 0; i < table._strings.length; i++) {
      table._index[table._strings[i]] = i;
    }
    final cnt = int.tryParse(root.getAttribute('count') ?? '');
    table._count = cnt ?? table._strings.length;
    return table;
  }

  /// Le um <si>: texto simples <t> ou concatenacao de runs <r><t>.
  static String _readSi(XmlElement si) {
    final t = si.firstChild('t');
    if (t != null) return t.text;
    final sb = StringBuffer();
    for (final r in si.childrenNamed('r')) {
      final rt = r.firstChild('t');
      if (rt != null) sb.write(rt.text);
    }
    return sb.toString();
  }

  /// Serializacao direta por StringBuffer (sem construir DOM) — critica para
  /// planilhas com muitas strings unicas. Ver docs/07-performance.md.
  String toXmlString() {
    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\r\n')
      ..write('<sst xmlns="')
      ..write(_mainNs)
      ..write('" count="')
      ..write(_count)
      ..write('" uniqueCount="')
      ..write(_strings.length)
      ..write('">');
    for (final s in _strings) {
      if (_needsPreserve(s)) {
        sb.write('<si><t xml:space="preserve">');
      } else {
        sb.write('<si><t>');
      }
      sb..write(XmlEscape.text(s))..write('</t></si>');
    }
    sb.write('</sst>');
    return sb.toString();
  }

  static bool _needsPreserve(String s) =>
      s.isNotEmpty &&
      (s.startsWith(' ') ||
          s.endsWith(' ') ||
          s.contains('\n') ||
          s.contains('\t'));
}

// port of org.apache.poi.xssf.model.SharedStringsTable (subconjunto MVP)
//
// Tabela de strings compartilhadas (sharedStrings.xml). Deduplica textos: cada
// string unica vira um indice reaproveitado pelas celulas (t="s").
library;

import '../../common/xml/dom.dart';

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

  String toXmlString() {
    final root = XmlElement('sst', [
      XmlAttribute('xmlns', _mainNs),
      XmlAttribute('count', '$_count'),
      XmlAttribute('uniqueCount', '${_strings.length}'),
    ]);
    for (final s in _strings) {
      final t = XmlElement('t');
      if (_needsPreserve(s)) t.setAttribute('xml:space', 'preserve');
      t.add(XmlText(s));
      root.add(XmlElement('si', null, [t]));
    }
    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }

  static bool _needsPreserve(String s) =>
      s.isNotEmpty &&
      (s.startsWith(' ') ||
          s.endsWith(' ') ||
          s.contains('\n') ||
          s.contains('\t'));
}

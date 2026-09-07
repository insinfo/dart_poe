// Port of org.apache.poi.xwpf.usermodel.XWPFTable
library;

import '../../common/xml/dom.dart';
import 'xwpf_table_row.dart';

class XWPFTable {
  int? _width; // em dxa (twips)
  final List<XWPFTableRow> _rows = [];

  XWPFTable();

  int? get width => _width;
  set width(int? val) => _width = val;
  void setWidth(int val) => _width = val;

  List<XWPFTableRow> get rows => List.unmodifiable(_rows);

  int get numberOfRows => _rows.length;

  XWPFTableRow createRow() {
    final row = XWPFTableRow();
    _rows.add(row);
    return row;
  }

  void addRow(XWPFTableRow row) {
    _rows.add(row);
  }

  XWPFTableRow? getRow(int index) {
    if (index >= 0 && index < _rows.length) {
      return _rows[index];
    }
    return null;
  }

  XmlElement toXmlNode() {
    final tblPrChildren = <XmlElement>[];
    if (_width != null) {
      tblPrChildren.add(XmlElement('w:tblW', [
        XmlAttribute('w:w', '$_width'),
        XmlAttribute('w:type', 'dxa'),
      ]));
    }

    // Bordas de tabela padrão
    tblPrChildren.add(XmlElement('w:tblBorders', const [], [
      XmlElement('w:top', [XmlAttribute('w:val', 'single'), XmlAttribute('w:sz', '4'), XmlAttribute('w:space', '0'), XmlAttribute('w:color', 'auto')]),
      XmlElement('w:left', [XmlAttribute('w:val', 'single'), XmlAttribute('w:sz', '4'), XmlAttribute('w:space', '0'), XmlAttribute('w:color', 'auto')]),
      XmlElement('w:bottom', [XmlAttribute('w:val', 'single'), XmlAttribute('w:sz', '4'), XmlAttribute('w:space', '0'), XmlAttribute('w:color', 'auto')]),
      XmlElement('w:right', [XmlAttribute('w:val', 'single'), XmlAttribute('w:sz', '4'), XmlAttribute('w:space', '0'), XmlAttribute('w:color', 'auto')]),
      XmlElement('w:insideH', [XmlAttribute('w:val', 'single'), XmlAttribute('w:sz', '4'), XmlAttribute('w:space', '0'), XmlAttribute('w:color', 'auto')]),
      XmlElement('w:insideV', [XmlAttribute('w:val', 'single'), XmlAttribute('w:sz', '4'), XmlAttribute('w:space', '0'), XmlAttribute('w:color', 'auto')]),
    ]));

    final tblChildren = <XmlNode>[];
    tblChildren.add(XmlElement('w:tblPr', const [], tblPrChildren));

    for (final row in _rows) {
      tblChildren.add(row.toXmlNode());
    }

    return XmlElement('w:tbl', const [], tblChildren);
  }

  factory XWPFTable.fromXml(XmlElement el) {
    final table = XWPFTable();
    final tblPr = el.firstChildNamed('w:tblPr') ?? el.firstChildNamed('tblPr');
    if (tblPr != null) {
      final w = tblPr.firstChildNamed('w:tblW') ?? tblPr.firstChildNamed('tblW');
      if (w != null) {
        final val = int.tryParse(w.getAttribute('w:w') ?? '');
        if (val != null) table.width = val;
      }
    }

    for (final child in el.children) {
      if (child is XmlElement) {
        final tag = child.qname;
        if (tag == 'w:tr' || tag == 'tr') {
          table.addRow(XWPFTableRow.fromXml(child));
        }
      }
    }

    return table;
  }
}

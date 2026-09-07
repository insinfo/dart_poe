// Port of org.apache.poi.xwpf.usermodel.XWPFTableRow
library;

import '../../common/xml/dom.dart';
import 'xwpf_table_cell.dart';

class XWPFTableRow {
  int? _height; // em dxa (twips)
  final List<XWPFTableCell> _cells = [];

  XWPFTableRow();

  int? get height => _height;
  set height(int? val) => _height = val;
  void setHeight(int val) => _height = val;

  List<XWPFTableCell> get tableCells => List.unmodifiable(_cells);

  XWPFTableCell createCell() {
    final cell = XWPFTableCell();
    _cells.add(cell);
    return cell;
  }

  void addCell(XWPFTableCell cell) {
    _cells.add(cell);
  }

  XWPFTableCell? getCell(int index) {
    if (index >= 0 && index < _cells.length) {
      return _cells[index];
    }
    return null;
  }

  XmlElement toXmlNode() {
    final trPrChildren = <XmlElement>[];
    if (_height != null) {
      trPrChildren.add(XmlElement('w:trHeight', [
        XmlAttribute('w:val', '$_height'),
        XmlAttribute('w:hRule', 'atLeast'),
      ]));
    }

    final trChildren = <XmlNode>[];
    if (trPrChildren.isNotEmpty) {
      trChildren.add(XmlElement('w:trPr', const [], trPrChildren));
    }

    for (final cell in _cells) {
      trChildren.add(cell.toXmlNode());
    }

    return XmlElement('w:tr', const [], trChildren);
  }

  factory XWPFTableRow.fromXml(XmlElement el) {
    final row = XWPFTableRow();
    final trPr = el.firstChildNamed('w:trPr') ?? el.firstChildNamed('trPr');
    if (trPr != null) {
      final h = trPr.firstChildNamed('w:trHeight') ?? trPr.firstChildNamed('trHeight');
      if (h != null) {
        final val = int.tryParse(h.getAttribute('w:val') ?? '');
        if (val != null) row.height = val;
      }
    }

    for (final child in el.children) {
      if (child is XmlElement) {
        final tag = child.qname;
        if (tag == 'w:tc' || tag == 'tc') {
          row.addCell(XWPFTableCell.fromXml(child));
        }
      }
    }

    return row;
  }
}

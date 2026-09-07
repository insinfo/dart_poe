// Port of org.apache.poi.xwpf.usermodel.XWPFTableCell
library;

import '../../common/xml/dom.dart';
import 'xwpf_paragraph.dart';

class XWPFTableCell {
  int? _width; // em dxa (twips)
  String? _color; // hexadecimal, ex: "EEEEEE"
  final List<XWPFParagraph> _paragraphs = [];

  XWPFTableCell();

  int? get width => _width;
  set width(int? val) => _width = val;
  void setWidth(int val) => _width = val;

  String? get color => _color;
  set color(String? val) => _color = val;
  void setColor(String val) => _color = val;

  List<XWPFParagraph> get paragraphs => List.unmodifiable(_paragraphs);

  XWPFParagraph createParagraph() {
    final p = XWPFParagraph();
    _paragraphs.add(p);
    return p;
  }

  void addParagraph(XWPFParagraph p) {
    _paragraphs.add(p);
  }

  String get text => _paragraphs.map((p) => p.text).join('\n');

  set text(String value) => setText(value);

  void setText(String value) {
    if (_paragraphs.isEmpty) {
      createParagraph();
    }
    final p = _paragraphs.first;
    if (p.runs.isEmpty) {
      p.createRun().text = value;
    } else {
      p.runs.first.text = value;
    }
  }

  XmlElement toXmlNode() {
    final tcPrChildren = <XmlElement>[];
    if (_width != null) {
      tcPrChildren.add(XmlElement('w:tcW', [
        XmlAttribute('w:w', '$_width'),
        XmlAttribute('w:type', 'dxa'),
      ]));
    }
    if (_color != null && _color!.isNotEmpty) {
      tcPrChildren.add(XmlElement('w:shd', [
        XmlAttribute('w:val', 'clear'),
        XmlAttribute('w:color', 'auto'),
        XmlAttribute('w:fill', _color!),
      ]));
    }

    final tcChildren = <XmlNode>[];
    if (tcPrChildren.isNotEmpty) {
      tcChildren.add(XmlElement('w:tcPr', const [], tcPrChildren));
    }

    if (_paragraphs.isEmpty) {
      tcChildren.add(XWPFParagraph().toXmlNode());
    } else {
      for (final p in _paragraphs) {
        tcChildren.add(p.toXmlNode());
      }
    }

    return XmlElement('w:tc', const [], tcChildren);
  }

  factory XWPFTableCell.fromXml(XmlElement el) {
    final cell = XWPFTableCell();
    final tcPr = el.firstChildNamed('w:tcPr') ?? el.firstChildNamed('tcPr');
    if (tcPr != null) {
      final w = tcPr.firstChildNamed('w:tcW') ?? tcPr.firstChildNamed('tcW');
      if (w != null) {
        final val = int.tryParse(w.getAttribute('w:w') ?? '');
        if (val != null) cell.width = val;
      }
      final shd = tcPr.firstChildNamed('w:shd') ?? tcPr.firstChildNamed('shd');
      if (shd != null) {
        cell.color = shd.getAttribute('w:fill');
      }
    }

    for (final child in el.children) {
      if (child is XmlElement) {
        final tag = child.qname;
        if (tag == 'w:p' || tag == 'p') {
          cell.addParagraph(XWPFParagraph.fromXml(child));
        }
      }
    }

    return cell;
  }
}

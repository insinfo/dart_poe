// Port of org.apache.poi.xslf.usermodel.XSLFTextShape / XSLFTextBox
library;

import '../../common/xml/dom.dart';
import 'xslf_text_paragraph.dart';

class XSLFTextShape {
  int id;
  String name;
  double x; // em pontos (pt)
  double y;
  double width;
  double height;
  final List<XSLFTextParagraph> _paragraphs = [];

  XSLFTextShape({
    this.id = 2,
    this.name = 'TextBox',
    this.x = 0,
    this.y = 0,
    this.width = 100,
    this.height = 50,
  });

  void setAnchor(double x, double y, double width, double height) {
    this.x = x;
    this.y = y;
    this.width = width;
    this.height = height;
  }

  List<XSLFTextParagraph> get textParagraphs => List.unmodifiable(_paragraphs);

  XSLFTextParagraph addNewTextParagraph() {
    final p = XSLFTextParagraph();
    _paragraphs.add(p);
    return p;
  }

  void addTextParagraph(XSLFTextParagraph p) {
    _paragraphs.add(p);
  }

  String get text => _paragraphs.map((p) => p.text).join('\n');

  set text(String value) => setText(value);

  void setText(String value) {
    if (_paragraphs.isEmpty) {
      addNewTextParagraph();
    }
    final p = _paragraphs.first;
    if (p.textRuns.isEmpty) {
      p.addNewTextRun().text = value;
    } else {
      p.textRuns.first.text = value;
    }
  }

  static const int _emuPerPoint = 12700;

  XmlElement toXmlNode() {
    final offX = (x * _emuPerPoint).round();
    final offY = (y * _emuPerPoint).round();
    final extW = (width * _emuPerPoint).round();
    final extH = (height * _emuPerPoint).round();

    final txBodyChildren = <XmlNode>[
      XmlElement('a:bodyPr'),
      XmlElement('a:lstStyle'),
    ];

    if (_paragraphs.isEmpty) {
      txBodyChildren.add(XSLFTextParagraph().toXmlNode());
    } else {
      for (final p in _paragraphs) {
        txBodyChildren.add(p.toXmlNode());
      }
    }

    return XmlElement('p:sp', const [], [
      XmlElement('p:nvSpPr', const [], [
        XmlElement('p:cNvPr', [
          XmlAttribute('id', '$id'),
          XmlAttribute('name', name),
        ]),
        XmlElement('p:cNvSpPr', [XmlAttribute('txBox', '1')]),
        XmlElement('p:nvPr'),
      ]),
      XmlElement('p:spPr', const [], [
        XmlElement('a:xfrm', const [], [
          XmlElement('a:off', [XmlAttribute('x', '$offX'), XmlAttribute('y', '$offY')]),
          XmlElement('a:ext', [XmlAttribute('cx', '$extW'), XmlAttribute('cy', '$extH')]),
        ]),
        XmlElement('a:prstGeom', [XmlAttribute('prst', 'rect')], [
          XmlElement('a:avLst'),
        ]),
      ]),
      XmlElement('p:txBody', const [], txBodyChildren),
    ]);
  }

  factory XSLFTextShape.fromXml(XmlElement el) {
    final shape = XSLFTextShape();
    final nvSpPr = el.firstChildNamed('p:nvSpPr') ?? el.firstChildNamed('nvSpPr');
    if (nvSpPr != null) {
      final cNvPr = nvSpPr.firstChildNamed('p:cNvPr') ?? nvSpPr.firstChildNamed('cNvPr');
      if (cNvPr != null) {
        final idVal = int.tryParse(cNvPr.getAttribute('id') ?? '');
        if (idVal != null) shape.id = idVal;
        shape.name = cNvPr.getAttribute('name') ?? 'TextBox';
      }
    }

    final spPr = el.firstChildNamed('p:spPr') ?? el.firstChildNamed('spPr');
    if (spPr != null) {
      final xfrm = spPr.firstChildNamed('a:xfrm') ?? spPr.firstChildNamed('xfrm');
      if (xfrm != null) {
        final off = xfrm.firstChildNamed('a:off') ?? xfrm.firstChildNamed('off');
        if (off != null) {
          final xVal = double.tryParse(off.getAttribute('x') ?? '');
          final yVal = double.tryParse(off.getAttribute('y') ?? '');
          if (xVal != null) shape.x = xVal / _emuPerPoint;
          if (yVal != null) shape.y = yVal / _emuPerPoint;
        }
        final ext = xfrm.firstChildNamed('a:ext') ?? xfrm.firstChildNamed('ext');
        if (ext != null) {
          final cxVal = double.tryParse(ext.getAttribute('cx') ?? '');
          final cyVal = double.tryParse(ext.getAttribute('cy') ?? '');
          if (cxVal != null) shape.width = cxVal / _emuPerPoint;
          if (cyVal != null) shape.height = cyVal / _emuPerPoint;
        }
      }
    }

    final txBody = el.firstChildNamed('p:txBody') ?? el.firstChildNamed('txBody');
    if (txBody != null) {
      for (final child in txBody.children) {
        if (child is XmlElement) {
          final tag = child.qname;
          if (tag == 'a:p' || tag == 'p') {
            shape.addTextParagraph(XSLFTextParagraph.fromXml(child));
          }
        }
      }
    }

    return shape;
  }
}

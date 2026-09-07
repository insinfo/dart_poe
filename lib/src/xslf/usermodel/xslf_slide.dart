// Port of org.apache.poi.xslf.usermodel.XSLFSlide
library;

import '../../common/xml/dom.dart';
import 'xslf_relation.dart';
import 'xslf_text_shape.dart';

class XSLFSlide {
  final int slideNumber;
  final String partName;
  final List<XSLFTextShape> _shapes = [];

  XSLFSlide({
    required this.slideNumber,
    required this.partName,
  });

  List<XSLFTextShape> get shapes => List.unmodifiable(_shapes);

  XSLFTextShape createTextBox() {
    var maxId = 1;
    for (final s in _shapes) {
      if (s.id > maxId) maxId = s.id;
    }
    final nextId = maxId + 1;
    final shape = XSLFTextShape(
      id: nextId,
      name: 'TextBox $nextId',
    );
    _shapes.add(shape);
    return shape;
  }

  void addShape(XSLFTextShape shape) {
    _shapes.add(shape);
  }

  String get title {
    if (_shapes.isNotEmpty) {
      return _shapes.first.text;
    }
    return '';
  }

  set title(String val) {
    if (_shapes.isEmpty) {
      final s = createTextBox();
      s.setAnchor(50, 40, 600, 60);
      s.setText(val);
    } else {
      _shapes.first.setText(val);
    }
  }

  String toXmlString() {
    final spTreeChildren = <XmlNode>[
      XmlElement('p:nvGrpSpPr', const [], [
        XmlElement('p:cNvPr', [XmlAttribute('id', '1'), XmlAttribute('name', '')]),
        XmlElement('p:cNvGrpSpPr'),
        XmlElement('p:nvPr'),
      ]),
      XmlElement('p:grpSpPr', const [], [
        XmlElement('a:xfrm', const [], [
          XmlElement('a:off', [XmlAttribute('x', '0'), XmlAttribute('y', '0')]),
          XmlElement('a:ext', [XmlAttribute('cx', '0'), XmlAttribute('cy', '0')]),
          XmlElement('a:chOff', [XmlAttribute('x', '0'), XmlAttribute('y', '0')]),
          XmlElement('a:chExt', [XmlAttribute('cx', '0'), XmlAttribute('cy', '0')]),
        ]),
      ]),
    ];

    for (final shape in _shapes) {
      spTreeChildren.add(shape.toXmlNode());
    }

    final root = XmlElement('p:sld', [
      XmlAttribute('xmlns:a', XSLFRelation.nsDrawingMl),
      XmlAttribute('xmlns:r', XSLFRelation.nsRelationships),
      XmlAttribute('xmlns:p', XSLFRelation.nsPresentationMl),
    ], [
      XmlElement('p:cSld', const [], [
        XmlElement('p:spTree', const [], spTreeChildren),
      ]),
      XmlElement('p:clrMapOvr', const [], [
        XmlElement('a:masterClrMapping'),
      ]),
    ]);

    final doc = XmlDocument(
      declaration: XmlDeclaration(
        version: '1.0',
        encoding: 'UTF-8',
        standalone: 'yes',
      ),
      children: [root],
    );

    return doc.toXmlString();
  }

  factory XSLFSlide.fromXml(String xml, int slideNumber, String partName) {
    final slide = XSLFSlide(slideNumber: slideNumber, partName: partName);
    final doc = XmlDocument.parse(xml);
    final root = doc.rootElement;

    final spTree = root.descendantsNamed('p:spTree').firstOrNull ??
        root.descendantsNamed('spTree').firstOrNull;
    if (spTree != null) {
      for (final child in spTree.children) {
        if (child is XmlElement) {
          final tag = child.qname;
          if (tag == 'p:sp' || tag == 'sp') {
            slide.addShape(XSLFTextShape.fromXml(child));
          }
        }
      }
    }

    return slide;
  }
}

// Port of org.apache.poi.xslf.usermodel.XSLFTextParagraph
library;

import '../../common/xml/dom.dart';
import 'xslf_text_run.dart';

enum TextAlign {
  left('l'),
  center('ctr'),
  right('r'),
  justify('just');

  final String value;
  const TextAlign(this.value);

  static TextAlign fromValue(String val) {
    return switch (val.toLowerCase()) {
      'ctr' || 'center' => TextAlign.center,
      'r' || 'right' => TextAlign.right,
      'just' || 'justify' => TextAlign.justify,
      _ => TextAlign.left,
    };
  }
}

class XSLFTextParagraph {
  TextAlign? _textAlign;
  final List<XSLFTextRun> _runs = [];

  XSLFTextParagraph();

  TextAlign? get textAlign => _textAlign;
  set textAlign(TextAlign? val) => _textAlign = val;
  void setTextAlign(TextAlign val) => _textAlign = val;

  List<XSLFTextRun> get textRuns => List.unmodifiable(_runs);

  XSLFTextRun addNewTextRun() {
    final r = XSLFTextRun();
    _runs.add(r);
    return r;
  }

  void addTextRun(XSLFTextRun run) {
    _runs.add(run);
  }

  String get text => _runs.map((r) => r.text).join();

  XmlElement toXmlNode() {
    final pChildren = <XmlNode>[];

    if (_textAlign != null) {
      pChildren.add(XmlElement('a:pPr', [
        XmlAttribute('algn', _textAlign!.value),
      ]));
    }

    for (final run in _runs) {
      pChildren.add(run.toXmlNode());
    }

    if (_runs.isEmpty) {
      pChildren.add(XmlElement('a:endParaRPr'));
    }

    return XmlElement('a:p', const [], pChildren);
  }

  factory XSLFTextParagraph.fromXml(XmlElement el) {
    final p = XSLFTextParagraph();
    final pPr = el.firstChildNamed('a:pPr') ?? el.firstChildNamed('pPr');
    if (pPr != null) {
      final algn = pPr.getAttribute('algn');
      if (algn != null) p.textAlign = TextAlign.fromValue(algn);
    }

    for (final child in el.children) {
      if (child is XmlElement) {
        final tag = child.qname;
        if (tag == 'a:r' || tag == 'r') {
          p.addTextRun(XSLFTextRun.fromXml(child));
        }
      }
    }

    return p;
  }
}

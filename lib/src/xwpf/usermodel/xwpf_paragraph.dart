// Port of org.apache.poi.xwpf.usermodel.XWPFParagraph
library;

import '../../common/xml/dom.dart';
import 'xwpf_run.dart';

enum ParagraphAlignment {
  left('left'),
  center('center'),
  right('right'),
  both('both'),
  distribute('distribute');

  final String value;
  const ParagraphAlignment(this.value);

  static ParagraphAlignment fromValue(String val) {
    return switch (val.toLowerCase()) {
      'center' => ParagraphAlignment.center,
      'right' || 'end' => ParagraphAlignment.right,
      'both' || 'justify' => ParagraphAlignment.both,
      'distribute' => ParagraphAlignment.distribute,
      _ => ParagraphAlignment.left,
    };
  }
}

class XWPFParagraph {
  ParagraphAlignment? _alignment;
  int? _spacingBefore; // em twips (dxa)
  int? _spacingAfter;
  bool _pageBreakBefore = false;
  final List<XWPFRun> _runs = [];

  XWPFParagraph();

  ParagraphAlignment? get alignment => _alignment;
  set alignment(ParagraphAlignment? val) => _alignment = val;
  void setAlignment(ParagraphAlignment val) => _alignment = val;

  int? get spacingBefore => _spacingBefore;
  set spacingBefore(int? val) => _spacingBefore = val;
  void setSpacingBefore(int val) => _spacingBefore = val;

  int? get spacingAfter => _spacingAfter;
  set spacingAfter(int? val) => _spacingAfter = val;
  void setSpacingAfter(int val) => _spacingAfter = val;

  bool get isPageBreakBefore => _pageBreakBefore;
  set isPageBreakBefore(bool val) => _pageBreakBefore = val;
  void setPageBreak(bool val) => _pageBreakBefore = val;

  List<XWPFRun> get runs => List.unmodifiable(_runs);

  XWPFRun createRun() {
    final run = XWPFRun();
    _runs.add(run);
    return run;
  }

  void addRun(XWPFRun run) {
    _runs.add(run);
  }

  String get text => _runs.map((r) => r.text).join();

  XmlElement toXmlNode() {
    final pPrChildren = <XmlElement>[];

    if (_alignment != null) {
      pPrChildren.add(XmlElement('w:jc', [XmlAttribute('w:val', _alignment!.value)]));
    }

    if (_spacingBefore != null || _spacingAfter != null) {
      final spAttrs = <XmlAttribute>[];
      if (_spacingBefore != null) {
        spAttrs.add(XmlAttribute('w:before', '$_spacingBefore'));
      }
      if (_spacingAfter != null) {
        spAttrs.add(XmlAttribute('w:after', '$_spacingAfter'));
      }
      pPrChildren.add(XmlElement('w:spacing', spAttrs));
    }

    if (_pageBreakBefore) {
      pPrChildren.add(XmlElement('w:pageBreakBefore'));
    }

    final pChildren = <XmlNode>[];
    if (pPrChildren.isNotEmpty) {
      pChildren.add(XmlElement('w:pPr', const [], pPrChildren));
    }

    for (final run in _runs) {
      pChildren.add(run.toXmlNode());
    }

    return XmlElement('w:p', const [], pChildren);
  }

  factory XWPFParagraph.fromXml(XmlElement el) {
    final p = XWPFParagraph();
    final pPr = el.firstChildNamed('w:pPr') ?? el.firstChildNamed('pPr');
    if (pPr != null) {
      final jc = pPr.firstChildNamed('w:jc') ?? pPr.firstChildNamed('jc');
      if (jc != null) {
        final val = jc.getAttribute('w:val');
        if (val != null) p.alignment = ParagraphAlignment.fromValue(val);
      }

      final sp = pPr.firstChildNamed('w:spacing') ?? pPr.firstChildNamed('spacing');
      if (sp != null) {
        final before = int.tryParse(sp.getAttribute('w:before') ?? '');
        if (before != null) p.spacingBefore = before;
        final after = int.tryParse(sp.getAttribute('w:after') ?? '');
        if (after != null) p.spacingAfter = after;
      }

      if (pPr.firstChildNamed('w:pageBreakBefore') != null ||
          pPr.firstChildNamed('pageBreakBefore') != null) {
        p.isPageBreakBefore = true;
      }
    }

    for (final child in el.children) {
      if (child is XmlElement) {
        final tag = child.qname;
        if (tag == 'w:r' || tag == 'r') {
          p.addRun(XWPFRun.fromXml(child));
        }
      }
    }

    return p;
  }
}

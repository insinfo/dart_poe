// Port of org.apache.poi.xwpf.usermodel.XWPFRun
library;

import '../../common/xml/dom.dart';

class XWPFRun {
  String _text = '';
  bool _isBold = false;
  bool _isItalic = false;
  bool _isStrikeThrough = false;
  bool _isUnderline = false;
  double? _fontSize; // em pontos (pt)
  String? _fontFamily;
  String? _color; // hexadecimal, ex: "FF0000"

  XWPFRun([String text = '']) : _text = text;

  String get text => _text;
  set text(String value) => _text = value;

  void setText(String value) => _text = value;

  bool get isBold => _isBold;
  set isBold(bool value) => _isBold = value;
  void setBold(bool value) => _isBold = value;

  bool get isItalic => _isItalic;
  set isItalic(bool value) => _isItalic = value;
  void setItalic(bool value) => _isItalic = value;

  bool get isStrikeThrough => _isStrikeThrough;
  set isStrikeThrough(bool value) => _isStrikeThrough = value;
  void setStrikeThrough(bool value) => _isStrikeThrough = value;

  bool get isUnderline => _isUnderline;
  set isUnderline(bool value) => _isUnderline = value;
  void setUnderline(bool value) => _isUnderline = value;

  double? get fontSize => _fontSize;
  set fontSize(double? value) => _fontSize = value;
  void setFontSize(double? value) => _fontSize = value;

  String? get fontFamily => _fontFamily;
  set fontFamily(String? value) => _fontFamily = value;
  void setFontFamily(String? value) => _fontFamily = value;

  String? get color => _color;
  set color(String? value) => _color = value;
  void setColor(String? value) => _color = value;

  void addBreak() {
    _text += '\n';
  }

  void addCarriageReturn() {
    _text += '\n';
  }

  XmlElement toXmlNode() {
    final rPrChildren = <XmlElement>[];

    if (_isBold) {
      rPrChildren.add(XmlElement('w:b'));
    }
    if (_isItalic) {
      rPrChildren.add(XmlElement('w:i'));
    }
    if (_isStrikeThrough) {
      rPrChildren.add(XmlElement('w:strike'));
    }
    if (_isUnderline) {
      rPrChildren.add(XmlElement('w:u', [XmlAttribute('w:val', 'single')]));
    }
    if (_color != null && _color!.isNotEmpty) {
      rPrChildren.add(XmlElement('w:color', [XmlAttribute('w:val', _color!)]));
    }
    if (_fontSize != null) {
      final halfPoints = (_fontSize! * 2).round();
      rPrChildren.add(XmlElement('w:sz', [XmlAttribute('w:val', '$halfPoints')]));
      rPrChildren.add(XmlElement('w:szCs', [XmlAttribute('w:val', '$halfPoints')]));
    }
    if (_fontFamily != null && _fontFamily!.isNotEmpty) {
      rPrChildren.add(XmlElement('w:rFonts', [
        XmlAttribute('w:ascii', _fontFamily!),
        XmlAttribute('w:hAnsi', _fontFamily!),
        XmlAttribute('w:cs', _fontFamily!),
      ]));
    }

    final children = <XmlNode>[];
    if (rPrChildren.isNotEmpty) {
      children.add(XmlElement('w:rPr', const [], rPrChildren));
    }

    if (_text.contains('\n')) {
      final parts = _text.split('\n');
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].isNotEmpty) {
          children.add(XmlElement(
            'w:t',
            [XmlAttribute('xml:space', 'preserve')],
            [XmlText(parts[i])],
          ));
        }
        if (i < parts.length - 1) {
          children.add(XmlElement('w:br'));
        }
      }
    } else if (_text.isNotEmpty) {
      children.add(XmlElement(
        'w:t',
        [XmlAttribute('xml:space', 'preserve')],
        [XmlText(_text)],
      ));
    }

    return XmlElement('w:r', const [], children);
  }

  factory XWPFRun.fromXml(XmlElement el) {
    final run = XWPFRun();
    final rPr = el.firstChildNamed('w:rPr') ?? el.firstChildNamed('rPr');
    if (rPr != null) {
      if (rPr.firstChildNamed('w:b') != null || rPr.firstChildNamed('b') != null) {
        run.isBold = true;
      }
      if (rPr.firstChildNamed('w:i') != null || rPr.firstChildNamed('i') != null) {
        run.isItalic = true;
      }
      if (rPr.firstChildNamed('w:strike') != null || rPr.firstChildNamed('strike') != null) {
        run.isStrikeThrough = true;
      }
      final u = rPr.firstChildNamed('w:u') ?? rPr.firstChildNamed('u');
      if (u != null && u.getAttribute('w:val') != 'none') {
        run.isUnderline = true;
      }
      final colorEl = rPr.firstChildNamed('w:color') ?? rPr.firstChildNamed('color');
      if (colorEl != null) {
        run.color = colorEl.getAttribute('w:val');
      }
      final szEl = rPr.firstChildNamed('w:sz') ?? rPr.firstChildNamed('sz');
      if (szEl != null) {
        final hp = double.tryParse(szEl.getAttribute('w:val') ?? '');
        if (hp != null) run.fontSize = hp / 2.0;
      }
      final fontEl = rPr.firstChildNamed('w:rFonts') ?? rPr.firstChildNamed('rFonts');
      if (fontEl != null) {
        run.fontFamily = fontEl.getAttribute('w:ascii') ??
            fontEl.getAttribute('w:hAnsi') ??
            fontEl.getAttribute('w:cs');
      }
    }

    final sb = StringBuffer();
    for (final child in el.children) {
      if (child is XmlElement) {
        final tag = child.qname;
        if (tag == 'w:t' || tag == 't') {
          sb.write(child.text);
        } else if (tag == 'w:br' || tag == 'br' || tag == 'w:cr' || tag == 'cr') {
          sb.write('\n');
        }
      }
    }
    run.text = sb.toString();
    return run;
  }
}

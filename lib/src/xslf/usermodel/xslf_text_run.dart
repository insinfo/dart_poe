// Port of org.apache.poi.xslf.usermodel.XSLFTextRun
library;

import '../../common/xml/dom.dart';

class XSLFTextRun {
  String _text = '';
  double? _fontSize; // em pt
  bool _isBold = false;
  bool _isItalic = false;
  bool _isUnderline = false;
  String? _fontColor; // hex RGB ex: "002060"
  String? _fontFamily;

  XSLFTextRun([String text = '']) : _text = text;

  String get text => _text;
  set text(String val) => _text = val;
  void setText(String val) => _text = val;

  double? get fontSize => _fontSize;
  set fontSize(double? val) => _fontSize = val;
  void setFontSize(double val) => _fontSize = val;

  bool get isBold => _isBold;
  set isBold(bool val) => _isBold = val;
  void setBold(bool val) => _isBold = val;

  bool get isItalic => _isItalic;
  set isItalic(bool val) => _isItalic = val;
  void setItalic(bool val) => _isItalic = val;

  bool get isUnderline => _isUnderline;
  set isUnderline(bool val) => _isUnderline = val;
  void setUnderline(bool val) => _isUnderline = val;

  String? get fontColor => _fontColor;
  set fontColor(String? val) => _fontColor = val;
  void setFontColor(String val) => _fontColor = val;

  String? get fontFamily => _fontFamily;
  set fontFamily(String? val) => _fontFamily = val;
  void setFontFamily(String val) => _fontFamily = val;

  XmlElement toXmlNode() {
    final rPrAttrs = <XmlAttribute>[];
    if (_fontSize != null) {
      rPrAttrs.add(XmlAttribute('sz', '${(_fontSize! * 100).round()}'));
    }
    if (_isBold) {
      rPrAttrs.add(XmlAttribute('b', '1'));
    }
    if (_isItalic) {
      rPrAttrs.add(XmlAttribute('i', '1'));
    }
    if (_isUnderline) {
      rPrAttrs.add(XmlAttribute('u', 'sng'));
    }

    final rPrChildren = <XmlElement>[];
    if (_fontColor != null && _fontColor!.isNotEmpty) {
      rPrChildren.add(XmlElement('a:solidFill', const [], [
        XmlElement('a:srgbClr', [XmlAttribute('val', _fontColor!)]),
      ]));
    }
    if (_fontFamily != null && _fontFamily!.isNotEmpty) {
      rPrChildren.add(XmlElement('a:latin', [XmlAttribute('typeface', _fontFamily!)]));
    }

    final rChildren = <XmlNode>[];
    if (rPrAttrs.isNotEmpty || rPrChildren.isNotEmpty) {
      rChildren.add(XmlElement('a:rPr', rPrAttrs, rPrChildren));
    }
    rChildren.add(XmlElement('a:t', const [], [XmlText(_text)]));

    return XmlElement('a:r', const [], rChildren);
  }

  factory XSLFTextRun.fromXml(XmlElement el) {
    final run = XSLFTextRun();
    final rPr = el.firstChildNamed('a:rPr') ?? el.firstChildNamed('rPr');
    if (rPr != null) {
      final sz = rPr.getAttribute('sz');
      if (sz != null) {
        final hp = double.tryParse(sz);
        if (hp != null) run.fontSize = hp / 100.0;
      }
      if (rPr.getAttribute('b') == '1' || rPr.getAttribute('b') == 'true') {
        run.isBold = true;
      }
      if (rPr.getAttribute('i') == '1' || rPr.getAttribute('i') == 'true') {
        run.isItalic = true;
      }
      if (rPr.getAttribute('u') != null && rPr.getAttribute('u') != 'none') {
        run.isUnderline = true;
      }
      final srgb = rPr.descendantsNamed('a:srgbClr').firstOrNull ??
          rPr.descendantsNamed('srgbClr').firstOrNull;
      if (srgb != null) {
        run.fontColor = srgb.getAttribute('val');
      }
      final latin = rPr.firstChildNamed('a:latin') ?? rPr.firstChildNamed('latin');
      if (latin != null) {
        run.fontFamily = latin.getAttribute('typeface');
      }
    }

    final t = el.firstChildNamed('a:t') ?? el.firstChildNamed('t');
    if (t != null) {
      run.text = t.text;
    }

    return run;
  }
}

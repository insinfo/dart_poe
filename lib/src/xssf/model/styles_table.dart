// port of org.apache.poi.xssf.model.StylesTable (subconjunto MVP)
//
// Pool de estilos do styles.xml: numFmts (custom), fonts, fills, borders e
// cellXfs. Estilo por indice inteiro (docs/05-modelo-e-api.md §5.3).
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/border_style.dart';
import '../../ss/usermodel/builtin_formats.dart';
import '../../ss/usermodel/fill_pattern_type.dart';
import '../../ss/usermodel/font_underline.dart';
import '../../ss/usermodel/horizontal_alignment.dart';
import '../../ss/usermodel/vertical_alignment.dart';

const String _mainNs =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const int _firstCustomNumFmtId = 164;

/// Registro de fonte (mapeia CTFont).
class FontRecord {
  String name;
  double size;
  bool bold;
  bool italic;
  FontUnderline underline;
  bool strikeout;
  String? colorArgb; // 'AARRGGBB' ou null

  FontRecord({
    this.name = 'Calibri',
    this.size = 11,
    this.bold = false,
    this.italic = false,
    this.underline = FontUnderline.none,
    this.strikeout = false,
    this.colorArgb,
  });

  FontRecord clone() => FontRecord(
      name: name,
      size: size,
      bold: bold,
      italic: italic,
      underline: underline,
      strikeout: strikeout,
      colorArgb: colorArgb);

  String key() => '$name|$size|$bold|$italic|${underline.token}|$strikeout|$colorArgb';
}

/// Preenchimento (subconjunto: patternFill com fg/bg opcionais).
class FillRecord {
  FillPatternType pattern;
  String? fgColorArgb;
  String? bgColorArgb;
  FillRecord({this.pattern = FillPatternType.noFill, this.fgColorArgb, this.bgColorArgb});
  String key() => '${pattern.token}|$fgColorArgb|$bgColorArgb';
}

/// Um lado de borda.
class BorderSide {
  BorderStyle style;
  String? colorArgb;
  BorderSide({this.style = BorderStyle.none, this.colorArgb});
  String key() => '${style.token}|$colorArgb';
}

class BorderRecord {
  BorderSide left = BorderSide();
  BorderSide right = BorderSide();
  BorderSide top = BorderSide();
  BorderSide bottom = BorderSide();
  String key() => '${left.key()}#${right.key()}#${top.key()}#${bottom.key()}';
}

/// Registro de formato de celula (mapeia CTXf em cellXfs).
class XfRecord {
  int numFmtId;
  int fontId;
  int fillId;
  int borderId;
  HorizontalAlignment? hAlign;
  VerticalAlignment? vAlign;
  bool wrapText;

  XfRecord({
    this.numFmtId = 0,
    this.fontId = 0,
    this.fillId = 0,
    this.borderId = 0,
    this.hAlign,
    this.vAlign,
    this.wrapText = false,
  });

  bool get hasAlignment =>
      hAlign != null || vAlign != null || wrapText;
}

class StylesTable {
  final List<FontRecord> fonts = [];
  final List<FillRecord> fills = [];
  final List<BorderRecord> borders = [];
  final List<XfRecord> cellXfs = [];
  final Map<int, String> numFmts = {}; // id -> format string (custom)
  int _nextCustomFmtId = _firstCustomNumFmtId;

  StylesTable();

  /// Inicializa os defaults minimos exigidos pelo Excel.
  factory StylesTable.createDefault() {
    final s = StylesTable();
    s.fonts.add(FontRecord()); // font 0
    s.fills.add(FillRecord(pattern: FillPatternType.noFill)); // fill 0 = none
    s.fills.add(FillRecord(pattern: FillPatternType.fineDots)); // fill 1 = gray125
    s.borders.add(BorderRecord()); // border 0 = vazio
    s.cellXfs.add(XfRecord()); // xf 0 = default
    return s;
  }

  // ---- format numerico ----

  String formatString(int numFmtId) {
    final custom = numFmts[numFmtId];
    if (custom != null) return custom;
    return BuiltinFormats.getBuiltinFormat(numFmtId) ?? 'General';
  }

  int putNumberFormat(String format) {
    final builtin = BuiltinFormats.getBuiltinFormatIndex(format);
    if (builtin >= 0) return builtin;
    for (final e in numFmts.entries) {
      if (e.value == format) return e.key;
    }
    final id = _nextCustomFmtId++;
    numFmts[id] = format;
    return id;
  }

  // ---- pools (dedup) ----

  int putFont(FontRecord f) {
    for (var i = 0; i < fonts.length; i++) {
      if (fonts[i].key() == f.key()) return i;
    }
    fonts.add(f);
    return fonts.length - 1;
  }

  int putFill(FillRecord f) {
    for (var i = 0; i < fills.length; i++) {
      if (fills[i].key() == f.key()) return i;
    }
    fills.add(f);
    return fills.length - 1;
  }

  int putBorder(BorderRecord b) {
    for (var i = 0; i < borders.length; i++) {
      if (borders[i].key() == b.key()) return i;
    }
    borders.add(b);
    return borders.length - 1;
  }

  /// Adiciona um xf novo (clone do default) e retorna seu indice.
  int createXf() {
    cellXfs.add(XfRecord());
    return cellXfs.length - 1;
  }

  // ---- parse ----

  factory StylesTable.parse(String xml) {
    final s = StylesTable();
    final root = XmlDocument.parse(xml).rootElement;

    final numFmtsEl = root.firstChild('numFmts');
    if (numFmtsEl != null) {
      for (final el in numFmtsEl.childrenNamed('numFmt')) {
        final id = int.tryParse(el.getAttribute('numFmtId') ?? '');
        final code = el.getAttribute('formatCode');
        if (id != null && code != null) {
          s.numFmts[id] = code;
          if (id >= s._nextCustomFmtId) s._nextCustomFmtId = id + 1;
        }
      }
    }

    final fontsEl = root.firstChild('fonts');
    if (fontsEl != null) {
      for (final el in fontsEl.childrenNamed('font')) {
        s.fonts.add(_parseFont(el));
      }
    }
    if (s.fonts.isEmpty) s.fonts.add(FontRecord());

    final fillsEl = root.firstChild('fills');
    if (fillsEl != null) {
      for (final el in fillsEl.childrenNamed('fill')) {
        s.fills.add(_parseFill(el));
      }
    }
    if (s.fills.isEmpty) {
      s.fills.add(FillRecord());
      s.fills.add(FillRecord(pattern: FillPatternType.fineDots));
    }

    final bordersEl = root.firstChild('borders');
    if (bordersEl != null) {
      for (final el in bordersEl.childrenNamed('border')) {
        s.borders.add(_parseBorder(el));
      }
    }
    if (s.borders.isEmpty) s.borders.add(BorderRecord());

    final cellXfsEl = root.firstChild('cellXfs');
    if (cellXfsEl != null) {
      for (final el in cellXfsEl.childrenNamed('xf')) {
        s.cellXfs.add(_parseXf(el));
      }
    }
    if (s.cellXfs.isEmpty) s.cellXfs.add(XfRecord());
    return s;
  }

  static FontRecord _parseFont(XmlElement el) {
    final f = FontRecord(bold: false);
    final name = el.firstChild('name')?.getAttribute('val');
    if (name != null) f.name = name;
    final sz = el.firstChild('sz')?.getAttribute('val');
    if (sz != null) f.size = double.tryParse(sz) ?? f.size;
    if (el.firstChild('b') != null) f.bold = _boolAttr(el.firstChild('b')!);
    if (el.firstChild('i') != null) f.italic = _boolAttr(el.firstChild('i')!);
    if (el.firstChild('strike') != null) {
      f.strikeout = _boolAttr(el.firstChild('strike')!);
    }
    final u = el.firstChild('u');
    if (u != null) {
      f.underline = FontUnderline.parse(u.getAttribute('val') ?? 'single') ??
          FontUnderline.single;
    }
    final color = el.firstChild('color');
    if (color != null) f.colorArgb = color.getAttribute('rgb');
    return f;
  }

  static FillRecord _parseFill(XmlElement el) {
    final pf = el.firstChild('patternFill');
    if (pf == null) return FillRecord();
    final pattern =
        FillPatternType.parse(pf.getAttribute('patternType')) ?? FillPatternType.noFill;
    final fg = pf.firstChild('fgColor')?.getAttribute('rgb');
    final bg = pf.firstChild('bgColor')?.getAttribute('rgb');
    return FillRecord(pattern: pattern, fgColorArgb: fg, bgColorArgb: bg);
  }

  static BorderRecord _parseBorder(XmlElement el) {
    final b = BorderRecord();
    b.left = _parseSide(el.firstChild('left'));
    b.right = _parseSide(el.firstChild('right'));
    b.top = _parseSide(el.firstChild('top'));
    b.bottom = _parseSide(el.firstChild('bottom'));
    return b;
  }

  static BorderSide _parseSide(XmlElement? el) {
    if (el == null) return BorderSide();
    final style = BorderStyle.parse(el.getAttribute('style')) ?? BorderStyle.none;
    final color = el.firstChild('color')?.getAttribute('rgb');
    return BorderSide(style: style, colorArgb: color);
  }

  static XfRecord _parseXf(XmlElement el) {
    final xf = XfRecord(
      numFmtId: int.tryParse(el.getAttribute('numFmtId') ?? '0') ?? 0,
      fontId: int.tryParse(el.getAttribute('fontId') ?? '0') ?? 0,
      fillId: int.tryParse(el.getAttribute('fillId') ?? '0') ?? 0,
      borderId: int.tryParse(el.getAttribute('borderId') ?? '0') ?? 0,
    );
    final al = el.firstChild('alignment');
    if (al != null) {
      xf.hAlign = HorizontalAlignment.parse(al.getAttribute('horizontal'));
      xf.vAlign = VerticalAlignment.parse(al.getAttribute('vertical'));
      xf.wrapText = al.getAttribute('wrapText') == '1';
    }
    return xf;
  }

  static bool _boolAttr(XmlElement el) {
    final v = el.getAttribute('val');
    return v == null || v == '1' || v == 'true';
  }

  // ---- write ----

  String toXmlString() {
    final root = XmlElement('styleSheet', [XmlAttribute('xmlns', _mainNs)]);

    if (numFmts.isNotEmpty) {
      final el = XmlElement('numFmts',
          [XmlAttribute('count', '${numFmts.length}')]);
      final ids = numFmts.keys.toList()..sort();
      for (final id in ids) {
        el.add(XmlElement('numFmt', [
          XmlAttribute('numFmtId', '$id'),
          XmlAttribute('formatCode', numFmts[id]!),
        ]));
      }
      root.add(el);
    }

    final fontsEl =
        XmlElement('fonts', [XmlAttribute('count', '${fonts.length}')]);
    for (final f in fonts) {
      fontsEl.add(_writeFont(f));
    }
    root.add(fontsEl);

    final fillsEl =
        XmlElement('fills', [XmlAttribute('count', '${fills.length}')]);
    for (final f in fills) {
      fillsEl.add(_writeFill(f));
    }
    root.add(fillsEl);

    final bordersEl =
        XmlElement('borders', [XmlAttribute('count', '${borders.length}')]);
    for (final b in borders) {
      bordersEl.add(_writeBorder(b));
    }
    root.add(bordersEl);

    // cellStyleXfs (obrigatorio ter ao menos 1)
    root.add(XmlElement('cellStyleXfs', [
      XmlAttribute('count', '1')
    ], [
      XmlElement('xf', [
        XmlAttribute('numFmtId', '0'),
        XmlAttribute('fontId', '0'),
        XmlAttribute('fillId', '0'),
        XmlAttribute('borderId', '0'),
      ])
    ]));

    final cellXfsEl =
        XmlElement('cellXfs', [XmlAttribute('count', '${cellXfs.length}')]);
    for (final xf in cellXfs) {
      cellXfsEl.add(_writeXf(xf));
    }
    root.add(cellXfsEl);

    // cellStyles (Normal)
    root.add(XmlElement('cellStyles', [
      XmlAttribute('count', '1')
    ], [
      XmlElement('cellStyle', [
        XmlAttribute('name', 'Normal'),
        XmlAttribute('xfId', '0'),
        XmlAttribute('builtinId', '0'),
      ])
    ]));

    final doc = XmlDocument(
        declaration: XmlDeclaration(
            version: '1.0', encoding: 'UTF-8', standalone: 'yes'),
        children: [root]);
    return doc.toXmlString();
  }

  static XmlElement _writeFont(FontRecord f) {
    final el = XmlElement('font');
    if (f.bold) el.add(XmlElement('b'));
    if (f.italic) el.add(XmlElement('i'));
    if (f.strikeout) el.add(XmlElement('strike'));
    if (f.underline != FontUnderline.none) {
      el.add(XmlElement('u',
          f.underline == FontUnderline.single
              ? null
              : [XmlAttribute('val', f.underline.token)]));
    }
    el.add(XmlElement('sz', [XmlAttribute('val', _num(f.size))]));
    if (f.colorArgb != null) {
      el.add(XmlElement('color', [XmlAttribute('rgb', f.colorArgb!)]));
    }
    el.add(XmlElement('name', [XmlAttribute('val', f.name)]));
    return el;
  }

  static XmlElement _writeFill(FillRecord f) {
    final pf = XmlElement('patternFill',
        [XmlAttribute('patternType', f.pattern.token)]);
    if (f.fgColorArgb != null) {
      pf.add(XmlElement('fgColor', [XmlAttribute('rgb', f.fgColorArgb!)]));
    }
    if (f.bgColorArgb != null) {
      pf.add(XmlElement('bgColor', [XmlAttribute('rgb', f.bgColorArgb!)]));
    }
    return XmlElement('fill', null, [pf]);
  }

  static XmlElement _writeBorder(BorderRecord b) {
    XmlElement side(String name, BorderSide s) {
      final el = XmlElement(name);
      if (s.style != BorderStyle.none) {
        el.setAttribute('style', s.style.token);
        if (s.colorArgb != null) {
          el.add(XmlElement('color', [XmlAttribute('rgb', s.colorArgb!)]));
        }
      }
      return el;
    }

    return XmlElement('border', null, [
      side('left', b.left),
      side('right', b.right),
      side('top', b.top),
      side('bottom', b.bottom),
      XmlElement('diagonal'),
    ]);
  }

  static XmlElement _writeXf(XfRecord xf) {
    final el = XmlElement('xf', [
      XmlAttribute('numFmtId', '${xf.numFmtId}'),
      XmlAttribute('fontId', '${xf.fontId}'),
      XmlAttribute('fillId', '${xf.fillId}'),
      XmlAttribute('borderId', '${xf.borderId}'),
      XmlAttribute('xfId', '0'),
    ]);
    if (xf.numFmtId != 0) el.setAttribute('applyNumberFormat', '1');
    if (xf.fontId != 0) el.setAttribute('applyFont', '1');
    if (xf.fillId != 0) el.setAttribute('applyFill', '1');
    if (xf.borderId != 0) el.setAttribute('applyBorder', '1');
    if (xf.hasAlignment) {
      el.setAttribute('applyAlignment', '1');
      final al = XmlElement('alignment');
      if (xf.hAlign != null) al.setAttribute('horizontal', xf.hAlign!.token);
      if (xf.vAlign != null) al.setAttribute('vertical', xf.vAlign!.token);
      if (xf.wrapText) al.setAttribute('wrapText', '1');
      el.add(al);
    }
    return el;
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}

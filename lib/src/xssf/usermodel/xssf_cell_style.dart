// port of org.apache.poi.xssf.usermodel.XSSFCellStyle (subconjunto MVP)
//
// Envolve um XfRecord (por indice) na StylesTable. Estilos sao agrupados por
// indice; alterar fills/borders cria/reaproveita entradas no pool (dedup).
library;

import '../../ss/usermodel/border_style.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/fill_pattern_type.dart';
import '../../ss/usermodel/font.dart';
import '../../ss/usermodel/horizontal_alignment.dart';
import '../../ss/usermodel/vertical_alignment.dart';
import '../model/styles_table.dart';
import 'xssf_font.dart';

class XSSFCellStyle implements CellStyle {
  final StylesTable _styles;
  final int _idx;

  XSSFCellStyle(this._styles, this._idx);

  XfRecord get _xf => _styles.cellXfs[_idx];

  @override
  int get index => _idx;

  @override
  void setFont(Font font) {
    if (font is! XSSFFont) {
      throw ArgumentError('setFont espera um XSSFFont');
    }
    _xf.fontId = _styles.putFont(font.record.clone());
  }

  @override
  int get fontIndex => _xf.fontId;

  @override
  int get dataFormat => _xf.numFmtId;
  @override
  set dataFormat(int v) => _xf.numFmtId = v;

  @override
  String get dataFormatString => _styles.formatString(_xf.numFmtId);

  @override
  HorizontalAlignment get alignment => _xf.hAlign ?? HorizontalAlignment.general;
  @override
  set alignment(HorizontalAlignment v) => _xf.hAlign = v;

  @override
  VerticalAlignment get verticalAlignment => _xf.vAlign ?? VerticalAlignment.bottom;
  @override
  set verticalAlignment(VerticalAlignment v) => _xf.vAlign = v;

  @override
  bool get wrapText => _xf.wrapText;
  @override
  set wrapText(bool v) => _xf.wrapText = v;

  // ---- fill ----

  FillRecord get _fill => _styles.fills[_xf.fillId];

  void _updateFill(FillRecord f) => _xf.fillId = _styles.putFill(f);

  @override
  FillPatternType get fillPattern => _fill.pattern;
  @override
  set fillPattern(FillPatternType v) {
    final cur = _fill;
    _updateFill(FillRecord(
        pattern: v, fgColorArgb: cur.fgColorArgb, bgColorArgb: cur.bgColorArgb));
  }

  @override
  String? get fillForegroundColorArgb => _fill.fgColorArgb;
  @override
  set fillForegroundColorArgb(String? v) {
    final cur = _fill;
    final pattern = cur.pattern == FillPatternType.noFill
        ? FillPatternType.solidForeground
        : cur.pattern;
    _updateFill(FillRecord(
        pattern: pattern, fgColorArgb: v, bgColorArgb: cur.bgColorArgb));
  }

  // ---- borders ----

  BorderRecord _cloneBorder() {
    final src = _styles.borders[_xf.borderId];
    final b = BorderRecord();
    b.left = BorderSide(style: src.left.style, colorArgb: src.left.colorArgb);
    b.right = BorderSide(style: src.right.style, colorArgb: src.right.colorArgb);
    b.top = BorderSide(style: src.top.style, colorArgb: src.top.colorArgb);
    b.bottom = BorderSide(style: src.bottom.style, colorArgb: src.bottom.colorArgb);
    return b;
  }

  void _setBorder(BorderRecord b) => _xf.borderId = _styles.putBorder(b);

  @override
  BorderStyle get borderTop => _styles.borders[_xf.borderId].top.style;
  @override
  set borderTop(BorderStyle v) {
    final b = _cloneBorder()..top.style = v;
    _setBorder(b);
  }

  @override
  BorderStyle get borderBottom => _styles.borders[_xf.borderId].bottom.style;
  @override
  set borderBottom(BorderStyle v) {
    final b = _cloneBorder()..bottom.style = v;
    _setBorder(b);
  }

  @override
  BorderStyle get borderLeft => _styles.borders[_xf.borderId].left.style;
  @override
  set borderLeft(BorderStyle v) {
    final b = _cloneBorder()..left.style = v;
    _setBorder(b);
  }

  @override
  BorderStyle get borderRight => _styles.borders[_xf.borderId].right.style;
  @override
  set borderRight(BorderStyle v) {
    final b = _cloneBorder()..right.style = v;
    _setBorder(b);
  }
}

// Port of org.apache.poi.hssf.usermodel.HSSFFont (subconjunto MVP).
//
// Envolve um HSSFFontRecord (por indice) no HSSFStylesTable. A resolucao de
// cor (colorArgb) precisa da tabela de estilos (paleta indexada BIFF8), por
// isso — ao contrario do XSSFFont, que envolve o FontRecord diretamente —
// este wrapper e por indice sobre o HSSFStylesTable, no mesmo espirito do
// HSSFCellStyle.
library;

import '../../ss/usermodel/font.dart';
import '../../ss/usermodel/font_underline.dart';
import '../model/hssf_styles_table.dart';
import '../record/style_records.dart';

class HSSFFont implements Font {
  final HSSFStylesTable _styles;
  final int _idx;

  HSSFFont(this._styles, this._idx);

  /// Indice deste font no pool (HSSFStylesTable.fonts).
  int get index => _idx;

  HSSFFontRecord get record => _styles.fonts[_idx];

  @override
  String get fontName => record.fontName;
  @override
  set fontName(String v) => record.fontName = v;

  @override
  double get fontHeightInPoints => record.height / 20.0;
  @override
  set fontHeightInPoints(double v) => record.height = (v * 20).round();

  @override
  bool get bold => record.bold;
  @override
  set bold(bool v) => record.bold = v;

  @override
  bool get italic => record.italic;
  @override
  set italic(bool v) => record.italic = v;

  @override
  FontUnderline get underline => _underlineFromByte(record.underline);
  @override
  set underline(FontUnderline v) => record.underline = _underlineToByte(v);

  @override
  bool get strikeout => record.strikeout;
  @override
  set strikeout(bool v) => record.strikeout = v;

  @override
  String? get colorArgb => _styles.colorArgbForIndex(record.colorPaletteIndex);
  @override
  set colorArgb(String? v) => record.colorPaletteIndex =
      v == null ? HSSFFontRecord.colorNormal : _styles.paletteIndexForColorArgb(v);

  static FontUnderline _underlineFromByte(int u) {
    switch (u) {
      case 0x01:
        return FontUnderline.single;
      case 0x02:
        return FontUnderline.double_;
      case 0x21:
        return FontUnderline.singleAccounting;
      case 0x22:
        return FontUnderline.doubleAccounting;
      default:
        return FontUnderline.none;
    }
  }

  static int _underlineToByte(FontUnderline v) {
    switch (v) {
      case FontUnderline.single:
        return 0x01;
      case FontUnderline.double_:
        return 0x02;
      case FontUnderline.singleAccounting:
        return 0x21;
      case FontUnderline.doubleAccounting:
        return 0x22;
      case FontUnderline.none:
        return 0x00;
    }
  }
}

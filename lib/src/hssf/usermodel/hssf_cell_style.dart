// Port of org.apache.poi.hssf.usermodel.HSSFCellStyle (subconjunto MVP).
//
// Envolve um ExtendedFormatRecord (por indice) no HSSFStylesTable. Ao
// contrario do XSSF (onde fill/border sao records separados, exigindo
// clonagem copy-on-write ao editar), no BIFF8 fill/border ja moram embutidos
// no proprio XF — entao mudar um atributo deste estilo apenas edita os bits
// do XF correspondente, sem afetar outros estilos.
library;

import '../../ss/usermodel/border_style.dart';
import '../../ss/usermodel/cell_style.dart';
import '../../ss/usermodel/fill_pattern_type.dart';
import '../../ss/usermodel/font.dart';
import '../../ss/usermodel/horizontal_alignment.dart';
import '../../ss/usermodel/vertical_alignment.dart';
import '../model/hssf_styles_table.dart';
import 'hssf_font.dart';

class HSSFCellStyle implements CellStyle {
  final HSSFStylesTable _styles;
  final int _idx;

  HSSFCellStyle(this._styles, this._idx);

  @override
  int get index => _idx;

  @override
  void setFont(Font font) {
    if (font is! HSSFFont) {
      throw ArgumentError('setFont espera um HSSFFont');
    }
    _styles.xfs[_idx].fontIndex = _styles.putFont(font.record.clone());
  }

  @override
  int get fontIndex => _styles.xfs[_idx].fontIndex;

  @override
  int get dataFormat => _styles.xfs[_idx].formatIndex;
  @override
  set dataFormat(int v) => _styles.xfs[_idx].formatIndex = v;

  @override
  String get dataFormatString => _styles.formatString(_styles.xfs[_idx].formatIndex);

  @override
  HorizontalAlignment get alignment => _styles.xfs[_idx].alignment;
  @override
  set alignment(HorizontalAlignment v) => _styles.xfs[_idx].alignment = v;

  @override
  VerticalAlignment get verticalAlignment => _styles.xfs[_idx].verticalAlignment;
  @override
  set verticalAlignment(VerticalAlignment v) => _styles.xfs[_idx].verticalAlignment = v;

  @override
  bool get wrapText => _styles.xfs[_idx].wrapText;
  @override
  set wrapText(bool v) => _styles.xfs[_idx].wrapText = v;

  // ---- fill ----

  @override
  FillPatternType get fillPattern => _styles.xfs[_idx].fillPattern;
  @override
  set fillPattern(FillPatternType v) => _styles.xfs[_idx].fillPattern = v;

  @override
  String? get fillForegroundColorArgb =>
      _styles.colorArgbForIndex(_styles.xfs[_idx].fillForegroundColor);
  @override
  set fillForegroundColorArgb(String? v) {
    final xf = _styles.xfs[_idx];
    if (v == null) {
      xf.fillForegroundColor = 0;
      return;
    }
    xf.fillForegroundColor = _styles.paletteIndexForColorArgb(v);
    if (xf.fillPattern == FillPatternType.noFill) {
      xf.fillPattern = FillPatternType.solidForeground;
    }
  }

  // ---- borders ----

  @override
  BorderStyle get borderTop => _styles.xfs[_idx].borderTop;
  @override
  set borderTop(BorderStyle v) => _styles.xfs[_idx].borderTop = v;

  @override
  BorderStyle get borderBottom => _styles.xfs[_idx].borderBottom;
  @override
  set borderBottom(BorderStyle v) => _styles.xfs[_idx].borderBottom = v;

  @override
  BorderStyle get borderLeft => _styles.xfs[_idx].borderLeft;
  @override
  set borderLeft(BorderStyle v) => _styles.xfs[_idx].borderLeft = v;

  @override
  BorderStyle get borderRight => _styles.xfs[_idx].borderRight;
  @override
  set borderRight(BorderStyle v) => _styles.xfs[_idx].borderRight = v;
}


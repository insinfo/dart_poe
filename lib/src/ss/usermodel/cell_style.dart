// port of org.apache.poi.ss.usermodel.CellStyle (subconjunto MVP)
library;

import 'border_style.dart';
import 'fill_pattern_type.dart';
import 'font.dart';
import 'horizontal_alignment.dart';
import 'vertical_alignment.dart';

abstract class CellStyle {
  /// Indice deste estilo no pool (StylesTable.cellXfs).
  int get index;

  /// Associa uma fonte a este estilo.
  void setFont(Font font);

  /// Indice da fonte associada (fontId).
  int get fontIndex;

  /// Indice do formato numerico (numFmtId).
  int get dataFormat;
  set dataFormat(int v);

  /// Format string do formato numerico.
  String get dataFormatString;

  HorizontalAlignment get alignment;
  set alignment(HorizontalAlignment v);

  VerticalAlignment get verticalAlignment;
  set verticalAlignment(VerticalAlignment v);

  bool get wrapText;
  set wrapText(bool v);

  FillPatternType get fillPattern;
  set fillPattern(FillPatternType v);

  /// Cor de preenchimento (foreground) ARGB hex, ou null.
  String? get fillForegroundColorArgb;
  set fillForegroundColorArgb(String? v);

  BorderStyle get borderTop;
  set borderTop(BorderStyle v);
  BorderStyle get borderBottom;
  set borderBottom(BorderStyle v);
  BorderStyle get borderLeft;
  set borderLeft(BorderStyle v);
  BorderStyle get borderRight;
  set borderRight(BorderStyle v);
}

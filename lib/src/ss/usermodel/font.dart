// port of org.apache.poi.ss.usermodel.Font (subconjunto MVP)
library;

import 'font_underline.dart';

abstract class Font {
  String get fontName;
  set fontName(String v);

  /// Altura em pontos.
  double get fontHeightInPoints;
  set fontHeightInPoints(double v);

  bool get bold;
  set bold(bool v);

  bool get italic;
  set italic(bool v);

  FontUnderline get underline;
  set underline(FontUnderline v);

  bool get strikeout;
  set strikeout(bool v);

  /// Cor ARGB em hex (ex.: 'FFFF0000'), ou null para automatica.
  String? get colorArgb;
  set colorArgb(String? v);
}

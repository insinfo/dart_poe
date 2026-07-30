// port of org.apache.poi.xssf.usermodel.XSSFFont (subconjunto MVP)
library;

import '../../ss/usermodel/font.dart';
import '../../ss/usermodel/font_underline.dart';
import '../model/styles_table.dart';

class XSSFFont implements Font {
  final FontRecord _rec;
  XSSFFont(this._rec);

  FontRecord get record => _rec;

  @override
  String get fontName => _rec.name;
  @override
  set fontName(String v) => _rec.name = v;

  @override
  double get fontHeightInPoints => _rec.size;
  @override
  set fontHeightInPoints(double v) => _rec.size = v;

  @override
  bool get bold => _rec.bold;
  @override
  set bold(bool v) => _rec.bold = v;

  @override
  bool get italic => _rec.italic;
  @override
  set italic(bool v) => _rec.italic = v;

  @override
  FontUnderline get underline => _rec.underline;
  @override
  set underline(FontUnderline v) => _rec.underline = v;

  @override
  bool get strikeout => _rec.strikeout;
  @override
  set strikeout(bool v) => _rec.strikeout = v;

  @override
  String? get colorArgb => _rec.colorArgb;
  @override
  set colorArgb(String? v) => _rec.colorArgb = v;
}

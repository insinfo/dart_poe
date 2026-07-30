// port of org.apache.poi.ss.usermodel.FontUnderline
// Tokens = ST_UnderlineValues (OOXML).
library;

enum FontUnderline {
  none('none'),
  single('single'),
  double_('double'),
  singleAccounting('singleAccounting'),
  doubleAccounting('doubleAccounting');

  final String token;
  const FontUnderline(this.token);

  static FontUnderline? parse(String? token) {
    if (token == null) return FontUnderline.none;
    for (final v in values) {
      if (v.token == token) return v;
    }
    return FontUnderline.none;
  }
}

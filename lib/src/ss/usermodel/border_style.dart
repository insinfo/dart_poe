// port of org.apache.poi.ss.usermodel.BorderStyle
// Tokens = ST_BorderStyle (OOXML).
library;

enum BorderStyle {
  none('none'),
  thin('thin'),
  medium('medium'),
  dashed('dashed'),
  dotted('dotted'),
  thick('thick'),
  double_('double'),
  hair('hair'),
  mediumDashed('mediumDashed'),
  dashDot('dashDot'),
  mediumDashDot('mediumDashDot'),
  dashDotDot('dashDotDot'),
  mediumDashDotDot('mediumDashDotDot'),
  slantedDashDot('slantDashDot');

  final String token;
  const BorderStyle(this.token);

  static BorderStyle? parse(String? token) {
    if (token == null) return null;
    for (final v in values) {
      if (v.token == token) return v;
    }
    return null;
  }
}

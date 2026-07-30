// port of org.apache.poi.ss.usermodel.HorizontalAlignment
// Tokens = ST_HorizontalAlignment (OOXML).
library;

enum HorizontalAlignment {
  general('general'),
  left('left'),
  center('center'),
  right('right'),
  fill('fill'),
  justify('justify'),
  centerSelection('centerContinuous'),
  distributed('distributed');

  final String token;
  const HorizontalAlignment(this.token);

  static HorizontalAlignment? parse(String? token) {
    if (token == null) return null;
    for (final v in values) {
      if (v.token == token) return v;
    }
    return null;
  }
}

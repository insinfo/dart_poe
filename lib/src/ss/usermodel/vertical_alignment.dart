// port of org.apache.poi.ss.usermodel.VerticalAlignment
// Tokens = ST_VerticalAlignment (OOXML).
library;

enum VerticalAlignment {
  top('top'),
  center('center'),
  bottom('bottom'),
  justify('justify'),
  distributed('distributed');

  final String token;
  const VerticalAlignment(this.token);

  static VerticalAlignment? parse(String? token) {
    if (token == null) return null;
    for (final v in values) {
      if (v.token == token) return v;
    }
    return null;
  }
}

// port of org.apache.poi.ss.usermodel.FillPatternType
// Tokens = ST_PatternType (OOXML).
library;

enum FillPatternType {
  noFill('none'),
  solidForeground('solid'),
  fineDots('gray125'),
  altBars('gray0625'),
  sparseDots('mediumGray'),
  thickHorizontalBands('darkHorizontal'),
  thickVerticalBands('darkVertical'),
  thickBackwardDiagonals('darkDown'),
  thickForwardDiagonals('darkUp'),
  bigSpots('darkGrid'),
  bricks('darkTrellis'),
  thinHorizontalBands('lightHorizontal'),
  thinVerticalBands('lightVertical'),
  thinBackwardDiagonals('lightDown'),
  thinForwardDiagonals('lightUp'),
  squares('lightGrid'),
  diamonds('lightTrellis'),
  lessDots('lightGray'),
  leastDots('darkGray');

  final String token;
  const FillPatternType(this.token);

  static FillPatternType? parse(String? token) {
    if (token == null) return null;
    for (final v in values) {
      if (v.token == token) return v;
    }
    return null;
  }
}

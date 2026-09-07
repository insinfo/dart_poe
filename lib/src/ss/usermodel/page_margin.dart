// Page margins in inches
library;

class PageMargin {
  double left;
  double right;
  double top;
  double bottom;
  double header;
  double footer;

  PageMargin({
    this.left = 0.7,
    this.right = 0.7,
    this.top = 0.75,
    this.bottom = 0.75,
    this.header = 0.3,
    this.footer = 0.3,
  });

  // Conversion helpers between inches and centimeters
  static double inchesToCm(double inches) => inches * 2.54;
  static double cmToInches(double cm) => cm / 2.54;
}

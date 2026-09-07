// Port of org.apache.poi.ss.usermodel.PrintSetup
library;

class PaperSize {
  PaperSize._();

  static const int letter = 1;
  static const int letterSmall = 2;
  static const int tabloid = 3;
  static const int ledger = 4;
  static const int legal = 5;
  static const int statement = 6;
  static const int executive = 7;
  static const int a3 = 8;
  static const int a4 = 9;
  static const int a4Small = 10;
  static const int a5 = 11;
  static const int b4 = 12;
  static const int b5 = 13;
}

class PrintSetup {
  int paperSize;
  int scale;
  int pageStart;
  int fitWidth;
  int fitHeight;
  bool landscape;
  bool leftToRight;
  bool noColor;
  bool draft;
  bool notes;
  int copies;

  PrintSetup({
    this.paperSize = PaperSize.a4,
    this.scale = 100,
    this.pageStart = 1,
    this.fitWidth = 1,
    this.fitHeight = 1,
    this.landscape = false,
    this.leftToRight = false,
    this.noColor = false,
    this.draft = false,
    this.notes = false,
    this.copies = 1,
  });
}

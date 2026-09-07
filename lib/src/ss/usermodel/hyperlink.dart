// Port of org.apache.poi.ss.usermodel.Hyperlink e org.apache.poi.common.usermodel.HyperlinkType
library;

enum HyperlinkType {
  none(-1),
  url(1),
  document(2),
  email(3),
  file(4);

  final int code;
  const HyperlinkType(this.code);
}

abstract class Hyperlink {
  String get address;
  set address(String address);

  String? get label;
  set label(String? label);

  HyperlinkType get type;

  int get firstRow;
  set firstRow(int row);

  int get lastRow;
  set lastRow(int row);

  int get firstColumn;
  set firstColumn(int col);

  int get lastColumn;
  set lastColumn(int col);
}

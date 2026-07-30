// Port of org.apache.poi.ss.usermodel.ClientAnchor
library;

enum AnchorType {
  moveAndResize(0),
  moveDontResize(2),
  dontMoveOrResize(3);

  final int value;
  const AnchorType(this.value);
}

/// Ancora de posicionamento de elemento visual em uma planilha (celulas e offsets).
abstract class ClientAnchor {
  int get col1;
  set col1(int value);

  int get row1;
  set row1(int value);

  int get col2;
  set col2(int value);

  int get row2;
  set row2(int value);

  int get dx1;
  set dx1(int value);

  int get dy1;
  set dy1(int value);

  int get dx2;
  set dx2(int value);

  int get dy2;
  set dy2(int value);

  AnchorType get anchorType;
  set anchorType(AnchorType type);
}

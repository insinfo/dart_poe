// Port of org.apache.poi.ss.usermodel.Comment
library;

import '../util/cell_address.dart';
import 'client_anchor.dart';

/// Interface para comentarios/anotacoes vinculados a uma celula.
abstract class Comment {
  String get author;
  set author(String value);

  String get string;
  set string(String value);

  CellAddress get address;
  set address(CellAddress address);

  int get row;
  set row(int row);

  int get col;
  set col(int col);

  bool get visible;
  set visible(bool visible);

  ClientAnchor? get clientAnchor;
}

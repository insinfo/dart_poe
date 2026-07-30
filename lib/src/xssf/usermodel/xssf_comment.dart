// Port of org.apache.poi.xssf.usermodel.XSSFComment
library;

import '../../ss/usermodel/client_anchor.dart';
import '../../ss/usermodel/comment.dart';
import '../../ss/util/cell_address.dart';
import '../model/comments_table.dart';

class XSSFComment implements Comment {
  final CommentsTable commentsTable;
  @override
  CellAddress address;
  int authorId;
  String _text;
  @override
  bool visible;
  @override
  ClientAnchor? clientAnchor;

  XSSFComment({
    required this.commentsTable,
    required this.address,
    this.authorId = 0,
    String text = '',
    this.visible = true,
    this.clientAnchor,
  }) : _text = text;

  @override
  String get author => commentsTable.getAuthor(authorId);

  @override
  set author(String value) {
    authorId = commentsTable.findAuthor(value);
  }

  @override
  String get string => _text;

  @override
  set string(String value) {
    _text = value;
  }

  @override
  int get row => address.row;

  @override
  set row(int row) {
    address = CellAddress(row, address.col);
  }

  @override
  int get col => address.col;

  @override
  set col(int col) {
    address = CellAddress(address.row, col);
  }
}

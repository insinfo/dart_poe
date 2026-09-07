// port of org.apache.poi.ss.usermodel.Cell (subconjunto MVP)
library;

import 'cell_style.dart';
import 'cell_type.dart';
import 'cell_value.dart';
import 'comment.dart';
import 'hyperlink.dart';

abstract class Cell {
  int get rowIndex;
  int get columnIndex;

  CellType get cellType;

  /// Valor efetivo (acucar Dart 3). Ver docs/05-modelo-e-api.md.
  CellValue get value;

  /// Define o valor a partir de num, String, bool, DateTime ou CellValue.
  void setCellValue(Object? v);

  double get numericCellValue;
  String get stringCellValue;
  bool get booleanCellValue;
  DateTime? get dateCellValue;

  /// Formula canonica (sem '='), ou null se a celula nao e formula.
  String? get cellFormula;
  set cellFormula(String? formula);
  void setCellFormula(String? formula);

  CellStyle? get cellStyle;
  set cellStyle(CellStyle? style);

  Comment? get cellComment;
  set cellComment(Comment? comment);

  Hyperlink? get hyperlink;
  set hyperlink(Hyperlink? link);
}

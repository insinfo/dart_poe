// Port of org.apache.poi.ss.usermodel.Table and TableStyleInfo
library;

import '../util/cell_range_address.dart';
import 'sheet.dart';

abstract class TableStyleInfo {
  String? get name;
  bool get showFirstColumn;
  bool get showLastColumn;
  bool get showRowStripes;
  bool get showColumnStripes;
}

abstract class TableColumn {
  int get id;
  String get name;
  set name(String val);

  String? get calculatedColumnFormula;
  set calculatedColumnFormula(String? formula);

  String? get totalsRowFormula;
  set totalsRowFormula(String? formula);

  String? get totalsRowFunction;
  set totalsRowFunction(String? func);

  String? get totalsRowLabel;
  set totalsRowLabel(String? label);
}

abstract class Table {
  String get name;
  set name(String val);

  String get displayName;
  set displayName(String val);

  Sheet get sheet;

  CellRangeAddress get range;
  set range(CellRangeAddress val);

  int get startRow;
  int get endRow;
  int get startCol;
  int get endCol;

  int get headerRowCount;
  set headerRowCount(int count);

  int get totalsRowCount;
  set totalsRowCount(int count);

  List<TableColumn> get columns;

  TableStyleInfo? get styleInfo;
  String? get styleName;
  set styleName(String? styleName);

  TableColumn? findColumnByName(String name);
}

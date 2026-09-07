// Port of org.apache.poi.ss.usermodel.PivotTable
library;

abstract class PivotTable {
  String get name;
  set name(String n);

  void addRowLabel(int columnIndex);
  void addColumnLabel(int columnIndex);
  void addDataColumn(int columnIndex, {String func, String? name});
}

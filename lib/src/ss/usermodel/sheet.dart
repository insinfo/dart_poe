// port of org.apache.poi.ss.usermodel.Sheet (subconjunto MVP)
library;

import '../util/cell_range_address.dart';
import 'row.dart';

abstract class Sheet {
  String get sheetName;

  /// Cria (ou retorna) a linha [rownum] (0-based).
  Row createRow(int rownum);

  /// Linha [rownum], ou null se ausente.
  Row? getRow(int rownum);

  /// Linhas existentes, em ordem crescente.
  Iterable<Row> get rows;

  int get firstRowNum;
  int get lastRowNum;
  int get physicalNumberOfRows;

  /// Une as celulas de [region] e retorna seu indice.
  int addMergedRegion(CellRangeAddress region);
  List<CellRangeAddress> get mergedRegions;

  /// Largura da coluna [columnIndex] em unidades de caractere (null = padrao).
  void setColumnWidth(int columnIndex, double widthInChars);
  double? getColumnWidth(int columnIndex);
}

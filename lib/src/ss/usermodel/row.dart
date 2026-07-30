// port of org.apache.poi.ss.usermodel.Row (subconjunto MVP)
library;

import 'cell.dart';

abstract class Row {
  int get rowNum;

  /// Cria (ou retorna) a celula na coluna [column] (0-based).
  Cell createCell(int column);

  /// Celula na coluna [column], ou null se ausente.
  Cell? getCell(int column);

  /// Celulas existentes desta linha, em ordem de coluna.
  Iterable<Cell> get cells;

  int get firstCellNum;
  int get lastCellNum;

  /// Altura da linha em pontos (null = padrao).
  double? get heightInPoints;
  set heightInPoints(double? v);
}

// port of org.apache.poi.ss.util.CellRangeAddress (+ Base) e CellRangeAddressList
//
// Faixa retangular de celulas [firstRow..lastRow] x [firstCol..lastCol],
// 0-based inclusivo. Usada em merges, dimensoes, defined names.
library;

import 'cell_reference.dart';

class CellRangeAddress {
  int firstRow;
  int lastRow;
  int firstCol;
  int lastCol;

  CellRangeAddress(this.firstRow, this.lastRow, this.firstCol, this.lastCol);

  int get numberOfCells => (lastRow - firstRow + 1) * (lastCol - firstCol + 1);

  bool isInRange(int row, int col) =>
      firstRow <= row && row <= lastRow && firstCol <= col && col <= lastCol;

  /// Ex.: "B2:D5" (ou "B2" se for uma unica celula).
  String formatAsString() {
    final first = CellReference.rowCol(firstRow, firstCol).formatAsString();
    if (firstRow == lastRow && firstCol == lastCol) return first;
    final last = CellReference.rowCol(lastRow, lastCol).formatAsString();
    return '$first:$last';
  }

  /// Faz o parse de "B2:D5" ou "B2".
  factory CellRangeAddress.valueOf(String ref) {
    final colon = ref.indexOf(':');
    if (colon < 0) {
      final r = CellReference(ref);
      return CellRangeAddress(r.row, r.row, r.col, r.col);
    }
    final a = CellReference(ref.substring(0, colon));
    final b = CellReference(ref.substring(colon + 1));
    final fr = a.row < 0 ? 0 : a.row;
    final lr = b.row < 0 ? a.row : b.row;
    return CellRangeAddress(
      fr < lr ? fr : lr,
      fr < lr ? lr : fr,
      a.col < b.col ? a.col : b.col,
      a.col < b.col ? b.col : a.col,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CellRangeAddress &&
      other.firstRow == firstRow &&
      other.lastRow == lastRow &&
      other.firstCol == firstCol &&
      other.lastCol == lastCol;

  @override
  int get hashCode => Object.hash(firstRow, lastRow, firstCol, lastCol);

  @override
  String toString() => 'CellRangeAddress[${formatAsString()}]';
}

/// Lista de faixas (usada por validacao de dados, formatacao condicional).
class CellRangeAddressList {
  final List<CellRangeAddress> ranges = [];

  void addCellRangeAddress(CellRangeAddress range) => ranges.add(range);

  int get size => ranges.length;
}

// port of org.apache.poi.ss.util.CellAddress
//
// Endereco imutavel (row, col) 0-based, sem marcadores absolutos.
library;

import 'cell_reference.dart';

class CellAddress implements Comparable<CellAddress> {
  final int row;
  final int col;

  const CellAddress(this.row, this.col);

  factory CellAddress.parse(String address) {
    final ref = CellReference(address);
    return CellAddress(ref.row, ref.col);
  }

  factory CellAddress.fromReference(CellReference ref) =>
      CellAddress(ref.row, ref.col);

  /// Formata como A1 (ex.: (1,1) -> "B2").
  String formatAsString() =>
      '${CellReference.convertNumToColString(col)}${row + 1}';

  @override
  int compareTo(CellAddress other) {
    if (row != other.row) return row - other.row;
    return col - other.col;
  }

  @override
  bool operator ==(Object other) =>
      other is CellAddress && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => formatAsString();
}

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
  int get numberOfRows => lastRow - firstRow + 1;
  int get numberOfColumns => lastCol - firstCol + 1;

  int get firstColumn => firstCol;
  set firstColumn(int val) => firstCol = val;
  int get lastColumn => lastCol;
  set lastColumn(int val) => lastCol = val;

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
  final List<CellRangeAddress> ranges;

  CellRangeAddressList([List<CellRangeAddress>? initial])
      : ranges = initial ?? <CellRangeAddress>[];

  factory CellRangeAddressList.fromCellRangeAddress(CellRangeAddress cra) =>
      CellRangeAddressList([cra]);

  factory CellRangeAddressList.fromSqref(String sqref) {
    final list = CellRangeAddressList();
    for (final part in sqref.trim().split(RegExp(r'\s+'))) {
      if (part.isNotEmpty) {
        list.addCellRangeAddress(CellRangeAddress.valueOf(part));
      }
    }
    return list;
  }

  void addCellRangeAddress(CellRangeAddress range) => ranges.add(range);

  CellRangeAddress getCellRangeAddress(int index) => ranges[index];

  int get size => ranges.length;
  int get countRanges => ranges.length;

  String get sqref => ranges.map((r) => r.formatAsString()).join(' ');

  int get serializedSize => 2 + 8 * ranges.length;

  void serialize(dynamic out) {
    out.writeShort(ranges.length);
    for (final r in ranges) {
      out.writeShort(r.firstRow);
      out.writeShort(r.lastRow);
      out.writeShort(r.firstCol);
      out.writeShort(r.lastCol);
    }
  }

  factory CellRangeAddressList.read(dynamic in_) {
    final count = in_.readUShort() as int;
    final list = CellRangeAddressList();
    for (var i = 0; i < count; i++) {
      final firstRow = in_.readUShort() as int;
      final lastRow = in_.readUShort() as int;
      final firstCol = in_.readUShort() as int;
      final lastCol = in_.readUShort() as int;
      list.addCellRangeAddress(CellRangeAddress(firstRow, lastRow, firstCol, lastCol));
    }
    return list;
  }
}


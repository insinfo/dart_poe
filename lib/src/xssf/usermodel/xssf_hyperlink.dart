// Port of org.apache.poi.xssf.usermodel.XSSFHyperlink
library;

import '../../ss/usermodel/hyperlink.dart';
import '../../ss/util/cell_reference.dart';

class XSSFHyperlink implements Hyperlink {
  @override
  final HyperlinkType type;

  @override
  String address;

  @override
  String? label;

  String? tooltip;
  String? location; // para links internos de documento (ex.: 'Sheet2!A1')

  int _firstRow = 0;
  int _lastRow = 0;
  int _firstCol = 0;
  int _lastCol = 0;

  String? relationshipId;

  XSSFHyperlink(this.type, {this.address = '', this.label, this.location});

  @override
  int get firstRow => _firstRow;
  @override
  set firstRow(int row) => _firstRow = row;

  @override
  int get lastRow => _lastRow;
  @override
  set lastRow(int row) => _lastRow = row;

  @override
  int get firstColumn => _firstCol;
  @override
  set firstColumn(int col) => _firstCol = col;

  @override
  int get lastColumn => _lastCol;
  @override
  set lastColumn(int col) => _lastCol = col;

  /// Retorna a referencia A1 da celula ou intervalo (ex.: 'A1' ou 'A1:B2').
  String get cellRef {
    final first = CellReference.rowCol(_firstRow, _firstCol).formatAsString();
    if (_firstRow == _lastRow && _firstCol == _lastCol) return first;
    final last = CellReference.rowCol(_lastRow, _lastCol).formatAsString();
    return '$first:$last';
  }

  set cellRef(String ref) {
    final colon = ref.indexOf(':');
    if (colon < 0) {
      final r = CellReference(ref);
      _firstRow = r.row;
      _lastRow = r.row;
      _firstCol = r.col;
      _lastCol = r.col;
    } else {
      final a = CellReference(ref.substring(0, colon));
      final b = CellReference(ref.substring(colon + 1));
      _firstRow = a.row < b.row ? a.row : b.row;
      _lastRow = a.row > b.row ? a.row : b.row;
      _firstCol = a.col < b.col ? a.col : b.col;
      _lastCol = a.col > b.col ? a.col : b.col;
    }
  }
}

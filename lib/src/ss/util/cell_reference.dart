// port of org.apache.poi.ss.util.CellReference
//
// Endereco de celula estilo A1 (com possiveis marcadores absolutos $ e nome de
// planilha). Conversao coluna<->indice fiel ao POI (base-26 bijetiva).
library;

/// Referencia a uma celula (ex.: "Sheet1!\$B\$3").
class CellReference {
  static const int _absoluteMarker = 0x24; // '$'

  final String? _sheetName;
  final int _rowIndex; // 0-based; -1 se ausente
  final int _colIndex; // 0-based; -1 se ausente
  final bool _isRowAbs;
  final bool _isColAbs;

  factory CellReference(String cellRef) => CellReference._parse(cellRef);

  CellReference.rowCol(int row, int col)
      : this.full(null, row, col, false, false);

  CellReference.full(this._sheetName, this._rowIndex, this._colIndex,
      this._isRowAbs, this._isColAbs);

  factory CellReference._parse(String cellRef) {
    String? sheet;
    var ref = cellRef;
    final bang = ref.lastIndexOf('!');
    if (bang >= 0) {
      sheet = _unquoteSheetName(ref.substring(0, bang));
      ref = ref.substring(bang + 1);
    }

    // separa parte de coluna (letras, com $ opcional) da parte de linha.
    var i = 0;
    var colAbs = false;
    if (i < ref.length && ref.codeUnitAt(i) == _absoluteMarker) {
      colAbs = true;
      i++;
    }
    final colStart = i;
    while (i < ref.length && _isLetter(ref.codeUnitAt(i))) {
      i++;
    }
    final colPart = ref.substring(colStart, i);

    var rowAbs = false;
    if (i < ref.length && ref.codeUnitAt(i) == _absoluteMarker) {
      rowAbs = true;
      i++;
    }
    final rowPart = ref.substring(i);

    final colIndex = colPart.isEmpty ? -1 : convertColStringToIndex(colPart);
    final rowIndex = rowPart.isEmpty ? -1 : (int.parse(rowPart) - 1);

    return CellReference.full(sheet, rowIndex, colIndex, rowAbs, colAbs);
  }

  String? get sheetName => _sheetName;
  int get row => _rowIndex;
  int get col => _colIndex;
  bool get isRowAbsolute => _isRowAbs;
  bool get isColAbsolute => _isColAbs;

  /// Formata como string A1 (ex.: "\$B\$3" ou "Sheet1!B3").
  String formatAsString() {
    final sb = StringBuffer();
    final sheet = _sheetName;
    if (sheet != null) {
      sb..write(_quoteSheetNameIfNeeded(sheet))..write('!');
    }
    if (_colIndex >= 0) {
      if (_isColAbs) sb.write(r'$');
      sb.write(convertNumToColString(_colIndex));
    }
    if (_rowIndex >= 0) {
      if (_isRowAbs) sb.write(r'$');
      sb.write(_rowIndex + 1);
    }
    return sb.toString();
  }

  @override
  String toString() => 'CellReference[${formatAsString()}]';

  @override
  bool operator ==(Object other) =>
      other is CellReference &&
      other._rowIndex == _rowIndex &&
      other._colIndex == _colIndex &&
      other._isRowAbs == _isRowAbs &&
      other._isColAbs == _isColAbs &&
      other._sheetName == _sheetName;

  @override
  int get hashCode => Object.hash(_rowIndex, _colIndex, _sheetName);

  // ---- conversao coluna <-> indice (fiel ao POI) ----

  /// Ex.: convertNumToColString(0)=="A", (3)=="D", (26)=="AA".
  static String convertNumToColString(int col) {
    var excelColNum = col + 1;
    final colRef = <int>[];
    var colRemain = excelColNum;
    while (colRemain > 0) {
      var thisPart = colRemain % 26;
      if (thisPart == 0) thisPart = 26;
      colRemain = (colRemain - thisPart) ~/ 26;
      colRef.insert(0, thisPart + 64); // 'A' == 65
    }
    return String.fromCharCodes(colRef);
  }

  /// Ex.: convertColStringToIndex("A")==0, ("AA")==26. Aceita $ inicial.
  static int convertColStringToIndex(String ref) {
    var retval = 0;
    final up = ref.toUpperCase();
    for (var k = 0; k < up.length; k++) {
      final c = up.codeUnitAt(k);
      if (c == _absoluteMarker) {
        if (k != 0) {
          throw ArgumentError("Bad col ref format '$ref'");
        }
        continue;
      }
      retval = (retval * 26) + (c - 0x41 + 1); // 'A' == 0x41
    }
    return retval - 1;
  }

  static bool _isLetter(int c) =>
      (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a);

  static String _unquoteSheetName(String s) {
    if (s.length >= 2 && s.startsWith("'") && s.endsWith("'")) {
      return s.substring(1, s.length - 1).replaceAll("''", "'");
    }
    return s;
  }

  static String _quoteSheetNameIfNeeded(String s) {
    var needsQuote = false;
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      final ok = _isLetter(c) || (c >= 0x30 && c <= 0x39) || c == 0x5f; // _ digitos letras
      if (!ok) {
        needsQuote = true;
        break;
      }
    }
    if (!needsQuote) return s;
    return "'${s.replaceAll("'", "''")}'";
  }
}

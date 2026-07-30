// Utilitario de parse de referencia A1 para o parser de formulas.
// Adaptado de xlsx_editor/lib/src/formula/parser.dart (Dart puro), com a
// conversao de coluna delegada ao nosso CellReference (fiel ao POI).
library;

import '../util/cell_reference.dart';

/// Partes de uma referencia A1 com ancoras.
typedef RefParts = ({int row, int col, bool absRow, bool absCol});

bool _isAsciiLetter(int c) =>
    (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A);
bool _isAsciiDigit(int c) => c >= 0x30 && c <= 0x39;

/// Interpreta um token de referencia A1 ("D8", "D\$92", "\$A\$1").
/// Retorna null se o texto nao for uma referencia valida.
RefParts? tryParseA1(String text) {
  var i = 0;
  var absCol = false;
  var absRow = false;
  if (i < text.length && text.codeUnitAt(i) == 0x24) {
    absCol = true;
    i++;
  }
  final colStart = i;
  while (i < text.length && _isAsciiLetter(text.codeUnitAt(i))) {
    i++;
  }
  final letters = i - colStart;
  if (letters < 1 || letters > 3) return null;
  final col =
      CellReference.convertColStringToIndex(text.substring(colStart, i));
  if (i < text.length && text.codeUnitAt(i) == 0x24) {
    absRow = true;
    i++;
  }
  final rowStart = i;
  while (i < text.length && _isAsciiDigit(text.codeUnitAt(i))) {
    i++;
  }
  if (i == rowStart || i != text.length) return null;
  final rowNum = int.tryParse(text.substring(rowStart));
  if (rowNum == null || rowNum < 1 || rowNum > 1048576) return null;
  if (col < 0 || col > 16383) return null;
  return (row: rowNum - 1, col: col, absRow: absRow, absCol: absCol);
}

// Celula somente-leitura entregue pelo caminho de streaming (XSSFReader).
library;

import '../../ss/usermodel/cell_value.dart';
import '../../ss/util/cell_reference.dart';

class StreamingCell {
  final int rowIndex;
  final int columnIndex;
  final CellValue value;

  const StreamingCell(this.rowIndex, this.columnIndex, this.value);

  String get reference =>
      CellReference.rowCol(rowIndex, columnIndex).formatAsString();

  double? get numericValue => switch (value) {
        NumberValue(:final value) => value,
        DateValue(:final value) => value.millisecondsSinceEpoch.toDouble(),
        FormulaValue(cached: NumberValue(:final value)) => value,
        _ => null,
      };

  String? get stringValue => switch (value) {
        TextValue(:final value) => value,
        FormulaValue(cached: TextValue(:final value)) => value,
        _ => null,
      };
}

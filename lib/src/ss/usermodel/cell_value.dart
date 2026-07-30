// Uniao selada de valor de celula (acucar idiomatico Dart 3 sobre o modelo POI).
// Ver docs/05-modelo-e-api.md §5.2.
library;

/// Codigos de erro do Excel (subconjunto). Espelha FormulaError do POI.
class ErrorCodes {
  ErrorCodes._();
  static const String nullError = '#NULL!';
  static const String div0 = '#DIV/0!';
  static const String value = '#VALUE!';
  static const String ref = '#REF!';
  static const String name = '#NAME?';
  static const String num = '#NUM!';
  static const String na = '#N/A';
}

enum FormulaKind { normal, array, shared, dataTable }

/// Valor efetivo de uma celula.
sealed class CellValue {
  const CellValue();
}

final class NumberValue extends CellValue {
  final double value;
  const NumberValue(this.value);
  @override
  bool operator ==(Object o) => o is NumberValue && o.value == value;
  @override
  int get hashCode => value.hashCode;
}

final class TextValue extends CellValue {
  final String value;
  const TextValue(this.value);
  @override
  bool operator ==(Object o) => o is TextValue && o.value == value;
  @override
  int get hashCode => value.hashCode;
}

final class BoolValue extends CellValue {
  final bool value;
  const BoolValue(this.value);
  @override
  bool operator ==(Object o) => o is BoolValue && o.value == value;
  @override
  int get hashCode => value.hashCode;
}

final class DateValue extends CellValue {
  final DateTime value;
  final bool date1904;
  const DateValue(this.value, {this.date1904 = false});
}

final class ErrorValue extends CellValue {
  final String code; // ex.: '#DIV/0!'
  const ErrorValue(this.code);
  @override
  bool operator ==(Object o) => o is ErrorValue && o.code == code;
  @override
  int get hashCode => code.hashCode;
}

final class FormulaValue extends CellValue {
  /// Formula canonica (sem '=' inicial).
  final String formula;

  /// Valor em cache (o ultimo resultado calculado pelo Excel), se houver.
  final CellValue? cached;
  final FormulaKind kind;
  const FormulaValue(this.formula, {this.cached, this.kind = FormulaKind.normal});
}

final class BlankValue extends CellValue {
  const BlankValue();
}

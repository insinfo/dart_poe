// Port of org.apache.poi.xssf.usermodel.XSSFDataValidationConstraint
library;

import '../../ss/usermodel/data_validation_constraint.dart';

class XSSFDataValidationConstraint implements DataValidationConstraint {
  final int _validationType;
  int _operator;
  List<String>? _explicitListValues;
  String? _formula1;
  String? _formula2;

  XSSFDataValidationConstraint(
    this._validationType, [
    this._operator = OperatorType.ignored,
    String? formula1,
    this._formula2,
  ]) {
    if (formula1 != null) {
      this.formula1 = formula1;
    }
  }


  factory XSSFDataValidationConstraint.fromExplicitList(List<String> explicitListValues) {
    final c = XSSFDataValidationConstraint(ValidationType.list, OperatorType.ignored);
    c.explicitListValues = explicitListValues;
    return c;
  }

  factory XSSFDataValidationConstraint.fromFormulaList(String listFormula) {
    return XSSFDataValidationConstraint(
      ValidationType.list,
      OperatorType.ignored,
      listFormula,
    );
  }

  @override
  int get validationType => _validationType;

  @override
  int get operator => _operator;

  @override
  set operator(int op) => _operator = op;

  @override
  List<String>? get explicitListValues => _explicitListValues;

  @override
  set explicitListValues(List<String>? values) {
    _explicitListValues = values;
    if (values != null && values.isNotEmpty) {
      _formula1 = '"${values.join(',')}"';
    }
  }

  @override
  String? get formula1 => _formula1;

  @override
  set formula1(String? f1) {
    _formula1 = f1;
    if (_validationType == ValidationType.list && f1 != null && f1.startsWith('"') && f1.endsWith('"') && f1.length >= 2) {
      final unquoted = f1.substring(1, f1.length - 1);
      _explicitListValues = unquoted.split(',');
    }
  }

  @override
  String? get formula2 => _formula2;

  @override
  set formula2(String? f2) => _formula2 = f2;
}

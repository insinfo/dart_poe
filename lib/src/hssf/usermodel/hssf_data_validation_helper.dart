// Port of org.apache.poi.hssf.usermodel.HSSFDataValidationHelper
library;

import '../../ss/usermodel/data_validation.dart';
import '../../ss/usermodel/data_validation_constraint.dart';
import '../../ss/usermodel/data_validation_helper.dart';
import '../../ss/util/cell_range_address.dart';
import 'hssf_data_validation.dart';
import 'hssf_data_validation_constraint.dart';

class HSSFDataValidationHelper implements DataValidationHelper {
  const HSSFDataValidationHelper();

  @override
  DataValidationConstraint createFormulaListConstraint(String listFormula) {
    return HSSFDataValidationConstraint.fromFormulaList(listFormula);
  }

  @override
  DataValidationConstraint createExplicitListConstraint(List<String> listOfValues) {
    return HSSFDataValidationConstraint.fromExplicitList(listOfValues);
  }

  @override
  DataValidationConstraint createNumericConstraint(
    int validationType,
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return HSSFDataValidationConstraint(validationType, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createIntegerConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return HSSFDataValidationConstraint(ValidationType.integer, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createDecimalConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return HSSFDataValidationConstraint(ValidationType.decimal, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createTextLengthConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return HSSFDataValidationConstraint(ValidationType.textLength, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createDateConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
    String? dateFormat,
  ]) {
    return HSSFDataValidationConstraint(ValidationType.date, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createTimeConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return HSSFDataValidationConstraint(ValidationType.time, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createCustomConstraint(String formula) {
    return HSSFDataValidationConstraint(ValidationType.formula, OperatorType.ignored, formula);
  }

  @override
  DataValidation createValidation(
    DataValidationConstraint constraint,
    CellRangeAddressList cellRangeAddressList,
  ) {
    return HSSFDataValidation(cellRangeAddressList, constraint);
  }
}

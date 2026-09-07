// Port of org.apache.poi.xssf.usermodel.XSSFDataValidationHelper
library;

import '../../ss/usermodel/data_validation.dart';
import '../../ss/usermodel/data_validation_constraint.dart';
import '../../ss/usermodel/data_validation_helper.dart';
import '../../ss/util/cell_range_address.dart';
import 'xssf_data_validation.dart';
import 'xssf_data_validation_constraint.dart';

class XSSFDataValidationHelper implements DataValidationHelper {
  const XSSFDataValidationHelper();

  @override
  DataValidationConstraint createFormulaListConstraint(String listFormula) {
    return XSSFDataValidationConstraint.fromFormulaList(listFormula);
  }

  @override
  DataValidationConstraint createExplicitListConstraint(List<String> listOfValues) {
    return XSSFDataValidationConstraint.fromExplicitList(listOfValues);
  }

  @override
  DataValidationConstraint createNumericConstraint(
    int validationType,
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return XSSFDataValidationConstraint(validationType, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createIntegerConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return XSSFDataValidationConstraint(ValidationType.integer, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createDecimalConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return XSSFDataValidationConstraint(ValidationType.decimal, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createTextLengthConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return XSSFDataValidationConstraint(ValidationType.textLength, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createDateConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
    String? dateFormat,
  ]) {
    return XSSFDataValidationConstraint(ValidationType.date, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createTimeConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]) {
    return XSSFDataValidationConstraint(ValidationType.time, operatorType, formula1, formula2);
  }

  @override
  DataValidationConstraint createCustomConstraint(String formula) {
    return XSSFDataValidationConstraint(ValidationType.formula, OperatorType.ignored, formula);
  }

  @override
  DataValidation createValidation(
    DataValidationConstraint constraint,
    CellRangeAddressList cellRangeAddressList,
  ) {
    return XSSFDataValidation(cellRangeAddressList, constraint);
  }
}

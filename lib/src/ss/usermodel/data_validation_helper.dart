// Port of org.apache.poi.ss.usermodel.DataValidationHelper
library;

import '../util/cell_range_address.dart';
import 'data_validation.dart';
import 'data_validation_constraint.dart';

abstract class DataValidationHelper {
  DataValidationConstraint createFormulaListConstraint(String listFormula);

  DataValidationConstraint createExplicitListConstraint(List<String> listOfValues);

  DataValidationConstraint createNumericConstraint(
    int validationType,
    int operatorType,
    String formula1, [
    String? formula2,
  ]);

  DataValidationConstraint createIntegerConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]);

  DataValidationConstraint createDecimalConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]);

  DataValidationConstraint createTextLengthConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]);

  DataValidationConstraint createDateConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
    String? dateFormat,
  ]);

  DataValidationConstraint createTimeConstraint(
    int operatorType,
    String formula1, [
    String? formula2,
  ]);

  DataValidationConstraint createCustomConstraint(String formula);

  DataValidation createValidation(
    DataValidationConstraint constraint,
    CellRangeAddressList cellRangeAddressList,
  );
}

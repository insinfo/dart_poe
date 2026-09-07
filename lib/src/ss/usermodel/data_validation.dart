// Port of org.apache.poi.ss.usermodel.DataValidation
library;

import '../util/cell_range_address.dart';
import 'data_validation_constraint.dart';

abstract final class ErrorStyle {
  static const int stop = 0x00;
  static const int warning = 0x01;
  static const int info = 0x02;
}

abstract class DataValidation {
  DataValidationConstraint get validationConstraint;

  int get errorStyle;
  set errorStyle(int errorStyle);

  bool get emptyCellAllowed;
  set emptyCellAllowed(bool allowed);

  bool get suppressDropDownArrow;
  set suppressDropDownArrow(bool suppress);

  bool get showPromptBox;
  set showPromptBox(bool show);

  bool get showErrorBox;
  set showErrorBox(bool show);

  String? get promptBoxTitle;
  String? get promptBoxText;
  void createPromptBox(String title, String text);

  String? get errorBoxTitle;
  String? get errorBoxText;
  void createErrorBox(String title, String text);

  CellRangeAddressList get regions;
}

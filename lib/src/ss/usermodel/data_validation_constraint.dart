// Port of org.apache.poi.ss.usermodel.DataValidationConstraint
library;

abstract final class ValidationType {
  static const int any = 0x00;
  static const int integer = 0x01;
  static const int decimal = 0x02;
  static const int list = 0x03;
  static const int date = 0x04;
  static const int time = 0x05;
  static const int textLength = 0x06;
  static const int formula = 0x07;
}

abstract final class OperatorType {
  static const int between = 0x00;
  static const int notBetween = 0x01;
  static const int equal = 0x02;
  static const int notEqual = 0x03;
  static const int greaterThan = 0x04;
  static const int lessThan = 0x05;
  static const int greaterOrEqual = 0x06;
  static const int lessOrEqual = 0x07;
  static const int ignored = 0x00;
}

abstract class DataValidationConstraint {
  int get validationType;

  int get operator;
  set operator(int operator);

  List<String>? get explicitListValues;
  set explicitListValues(List<String>? explicitListValues);

  String? get formula1;
  set formula1(String? formula1);

  String? get formula2;
  set formula2(String? formula2);
}

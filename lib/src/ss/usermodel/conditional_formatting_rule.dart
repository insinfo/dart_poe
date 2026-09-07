// Port of org.apache.poi.ss.usermodel.ConditionalFormattingRule and formatting blocks
library;

class ColorScaleFormatting {
  List<String> colors;
  List<String> types; // 'min', 'max', 'num', 'percent', etc.
  List<String?> values;

  ColorScaleFormatting({
    List<String>? colors,
    List<String>? types,
    List<String?>? values,
  })  : colors = colors ?? [],
        types = types ?? [],
        values = values ?? [];
}

class DataBarFormatting {
  String color;
  String minType;
  String? minValue;
  String maxType;
  String? maxValue;

  DataBarFormatting({
    this.color = 'FF638EC6',
    this.minType = 'min',
    this.minValue,
    this.maxType = 'max',
    this.maxValue,
  });
}

class IconMultiStateFormatting {
  String iconSet;
  List<String> types;
  List<String?> values;

  IconMultiStateFormatting({
    this.iconSet = '3TrafficLights1',
    List<String>? types,
    List<String?>? values,
  })  : types = types ?? [],
        values = values ?? [];
}

abstract class ConditionalFormattingRule {
  int get conditionType;
  int get comparisonOperator;
  String? get formula1;
  String? get formula2;

  ColorScaleFormatting? get colorScaleFormatting;
  DataBarFormatting? get dataBarFormatting;
  IconMultiStateFormatting? get iconSetFormatting;
}

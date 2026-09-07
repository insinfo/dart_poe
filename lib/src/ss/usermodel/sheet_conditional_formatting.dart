// Port of org.apache.poi.ss.usermodel.SheetConditionalFormatting
library;

import '../util/cell_range_address.dart';
import 'conditional_formatting.dart';
import 'conditional_formatting_rule.dart';

abstract class SheetConditionalFormatting {
  int addConditionalFormatting(
    List<CellRangeAddress> regions,
    List<ConditionalFormattingRule> cfRules,
  );

  ConditionalFormatting? getConditionalFormattingAt(int index);

  int get numConditionalFormattings;

  void removeConditionalFormatting(int index);

  ConditionalFormattingRule createConditionalFormattingRule(
    int comparisonOperation,
    String formula1, [
    String? formula2,
  ]);

  ConditionalFormattingRule createConditionalFormattingFormulaRule(String formula);

  ConditionalFormattingRule createColorScaleRule({
    required List<String> colors,
    List<String>? types,
    List<String?>? values,
  });

  ConditionalFormattingRule createDataBarRule({
    String color = 'FF638EC6',
    String minType = 'min',
    String? minValue,
    String maxType = 'max',
    String? maxValue,
  });

  ConditionalFormattingRule createIconSetRule({
    String iconSet = '3TrafficLights1',
    List<String>? types,
    List<String?>? values,
  });
}

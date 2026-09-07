// Port of org.apache.poi.hssf.usermodel.HSSFSheetConditionalFormatting
library;

import '../../ss/usermodel/comparison_operator.dart';
import '../../ss/usermodel/condition_type.dart';
import '../../ss/usermodel/conditional_formatting.dart';
import '../../ss/usermodel/conditional_formatting_rule.dart';
import '../../ss/usermodel/sheet_conditional_formatting.dart';
import '../../ss/util/cell_range_address.dart';
import 'hssf_conditional_formatting.dart';
import 'hssf_conditional_formatting_rule.dart';
import 'hssf_sheet.dart';

class HSSFSheetConditionalFormatting implements SheetConditionalFormatting {
  final HSSFSheet _sheet;

  HSSFSheetConditionalFormatting(this._sheet);

  @override
  int addConditionalFormatting(
    List<CellRangeAddress> regions,
    List<ConditionalFormattingRule> cfRules,
  ) {
    final hRules = cfRules.whereType<HSSFConditionalFormattingRule>().toList();
    final cf = HSSFConditionalFormatting(regions, hRules);
    _sheet.conditionalFormattings.add(cf);
    return _sheet.conditionalFormattings.length - 1;
  }

  @override
  ConditionalFormatting? getConditionalFormattingAt(int index) {
    if (index >= 0 && index < _sheet.conditionalFormattings.length) {
      return _sheet.conditionalFormattings[index];
    }
    return null;
  }

  @override
  int get numConditionalFormattings => _sheet.conditionalFormattings.length;

  @override
  void removeConditionalFormatting(int index) {
    if (index >= 0 && index < _sheet.conditionalFormattings.length) {
      _sheet.conditionalFormattings.removeAt(index);
    }
  }

  @override
  ConditionalFormattingRule createConditionalFormattingRule(
    int comparisonOperation,
    String formula1, [
    String? formula2,
  ]) {
    return HSSFConditionalFormattingRule(
      conditionType: ConditionType.cellValueIs,
      comparisonOperator: comparisonOperation,
      formula1: formula1,
      formula2: formula2,
    );
  }

  @override
  ConditionalFormattingRule createConditionalFormattingFormulaRule(String formula) {
    return HSSFConditionalFormattingRule(
      conditionType: ConditionType.formula,
      comparisonOperator: ComparisonOperator.noComparison,
      formula1: formula,
    );
  }

  @override
  ConditionalFormattingRule createColorScaleRule({
    required List<String> colors,
    List<String>? types,
    List<String?>? values,
  }) {
    throw UnsupportedError('ColorScale rule not supported in legacy BIFF8 format.');
  }

  @override
  ConditionalFormattingRule createDataBarRule({
    String color = 'FF638EC6',
    String minType = 'min',
    String? minValue,
    String maxType = 'max',
    String? maxValue,
  }) {
    throw UnsupportedError('DataBar rule not supported in legacy BIFF8 format.');
  }

  @override
  ConditionalFormattingRule createIconSetRule({
    String iconSet = '3TrafficLights1',
    List<String>? types,
    List<String?>? values,
  }) {
    throw UnsupportedError('IconSet rule not supported in legacy BIFF8 format.');
  }
}

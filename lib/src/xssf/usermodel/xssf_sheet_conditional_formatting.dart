// Port of org.apache.poi.xssf.usermodel.XSSFSheetConditionalFormatting
library;

import '../../ss/usermodel/comparison_operator.dart';
import '../../ss/usermodel/condition_type.dart';
import '../../ss/usermodel/conditional_formatting.dart';
import '../../ss/usermodel/conditional_formatting_rule.dart';
import '../../ss/usermodel/sheet_conditional_formatting.dart';
import '../../ss/util/cell_range_address.dart';
import 'xssf_conditional_formatting.dart';
import 'xssf_conditional_formatting_rule.dart';
import 'xssf_sheet.dart';

class XSSFSheetConditionalFormatting implements SheetConditionalFormatting {
  final XSSFSheet _sheet;

  XSSFSheetConditionalFormatting(this._sheet);

  @override
  int addConditionalFormatting(
    List<CellRangeAddress> regions,
    List<ConditionalFormattingRule> cfRules,
  ) {
    final xRules = cfRules.whereType<XSSFConditionalFormattingRule>().toList();
    final cf = XSSFConditionalFormatting(regions, xRules);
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
    return XSSFConditionalFormattingRule(
      conditionType: ConditionType.cellValueIs,
      comparisonOperator: comparisonOperation,
      formula1: formula1,
      formula2: formula2,
    );
  }

  @override
  ConditionalFormattingRule createConditionalFormattingFormulaRule(String formula) {
    return XSSFConditionalFormattingRule(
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
    final effectiveTypes = types ?? (colors.length == 2 ? ['min', 'max'] : ['min', 'percentile', 'max']);
    final effectiveValues = values ?? List<String?>.filled(colors.length, null);
    return XSSFConditionalFormattingRule(
      conditionType: ConditionType.colorScale,
      colorScaleFormatting: ColorScaleFormatting(
        colors: colors,
        types: effectiveTypes,
        values: effectiveValues,
      ),
    );
  }

  @override
  ConditionalFormattingRule createDataBarRule({
    String color = 'FF638EC6',
    String minType = 'min',
    String? minValue,
    String maxType = 'max',
    String? maxValue,
  }) {
    return XSSFConditionalFormattingRule(
      conditionType: ConditionType.dataBar,
      dataBarFormatting: DataBarFormatting(
        color: color,
        minType: minType,
        minValue: minValue,
        maxType: maxType,
        maxValue: maxValue,
      ),
    );
  }

  @override
  ConditionalFormattingRule createIconSetRule({
    String iconSet = '3TrafficLights1',
    List<String>? types,
    List<String?>? values,
  }) {
    final effectiveTypes = types ?? ['percent', 'percent', 'percent'];
    final effectiveValues = values ?? ['0', '33', '67'];
    return XSSFConditionalFormattingRule(
      conditionType: ConditionType.iconSet,
      iconSetFormatting: IconMultiStateFormatting(
        iconSet: iconSet,
        types: effectiveTypes,
        values: effectiveValues,
      ),
    );
  }
}

// Port of org.apache.poi.hssf.usermodel.HSSFConditionalFormattingRule
library;

import 'dart:typed_data';

import '../../ss/formula/ast.dart';
import '../../ss/formula/parser.dart';
import '../../ss/usermodel/comparison_operator.dart';
import '../../ss/usermodel/conditional_formatting_rule.dart';
import '../record/cf_rule_record.dart';
import '../record/formula/ptg_codec.dart';

class HSSFConditionalFormattingRule implements ConditionalFormattingRule {
  @override
  final int conditionType;
  @override
  final int comparisonOperator;
  @override
  final String? formula1;
  @override
  final String? formula2;

  HSSFConditionalFormattingRule({
    required this.conditionType,
    this.comparisonOperator = ComparisonOperator.noComparison,
    this.formula1,
    this.formula2,
  });

  factory HSSFConditionalFormattingRule.fromRecord(CFRuleRecord record) {
    final f1 = _decodeFormula(record.formula1Tokens);
    final f2 = _decodeFormula(record.formula2Tokens);
    return HSSFConditionalFormattingRule(
      conditionType: record.conditionType,
      comparisonOperator: record.comparisonOperation,
      formula1: f1,
      formula2: f2,
    );
  }

  CFRuleRecord createCFRuleRecord() {
    Uint8List f1Tokens;
    if (formula1 != null && formula1!.isNotEmpty) {
      f1Tokens = _encodeFormula(formula1!);
    } else {
      f1Tokens = Uint8List(0);
    }

    Uint8List f2Tokens;
    if (formula2 != null && formula2!.isNotEmpty) {
      f2Tokens = _encodeFormula(formula2!);
    } else {
      f2Tokens = Uint8List(0);
    }

    return CFRuleRecord(
      conditionType: conditionType,
      comparisonOperation: comparisonOperator,
      formula1Tokens: f1Tokens,
      formula2Tokens: f2Tokens,
    );
  }

  static Uint8List _encodeFormula(String f) {
    var formula = f.trim();
    if (formula.startsWith('=')) {
      formula = formula.substring(1).trim();
    }
    try {
      final expr = parseFormula(formula);
      return encodeFormulaToPtgBytes(expr);
    } catch (_) {
      return Uint8List(0);
    }
  }

  static String? _decodeFormula(Uint8List bytes) {
    if (bytes.isEmpty) return null;
    try {
      final expr = decodePtgBytesToFormula(bytes);
      return exprToFormula(expr);
    } catch (_) {
      return null;
    }
  }

  @override
  ColorScaleFormatting? get colorScaleFormatting => null;

  @override
  DataBarFormatting? get dataBarFormatting => null;

  @override
  IconMultiStateFormatting? get iconSetFormatting => null;
}

// Port of org.apache.poi.hssf.usermodel.HSSFConditionalFormatting
library;

import '../../ss/usermodel/conditional_formatting.dart';
import '../../ss/usermodel/conditional_formatting_rule.dart';
import '../../ss/util/cell_range_address.dart';
import '../record/cf_header_record.dart';
import 'hssf_conditional_formatting_rule.dart';

class HSSFConditionalFormatting implements ConditionalFormatting {
  List<CellRangeAddress> _ranges;
  final List<HSSFConditionalFormattingRule> _rules;

  HSSFConditionalFormatting(
    List<CellRangeAddress> ranges, [
    List<HSSFConditionalFormattingRule>? rules,
  ])  : _ranges = List.of(ranges),
        _rules = rules != null ? List.of(rules) : [];

  factory HSSFConditionalFormatting.fromRecords(
    CFHeaderRecord header,
    List<HSSFConditionalFormattingRule> rules,
  ) {
    return HSSFConditionalFormatting(header.cellRanges.ranges, rules);
  }

  CFHeaderRecord createHeaderRecord() {
    final rangeList = CellRangeAddressList(_ranges);
    CellRangeAddress enclosing = CellRangeAddress(0, 0, 0, 0);
    if (_ranges.isNotEmpty) {
      var minR = _ranges.first.firstRow;
      var maxR = _ranges.first.lastRow;
      var minC = _ranges.first.firstCol;
      var maxC = _ranges.first.lastCol;
      for (final r in _ranges) {
        if (r.firstRow < minR) minR = r.firstRow;
        if (r.lastRow > maxR) maxR = r.lastRow;
        if (r.firstCol < minC) minC = r.firstCol;
        if (r.lastCol > maxC) maxC = r.lastCol;
      }
      enclosing = CellRangeAddress(minR, maxR, minC, maxC);
    }
    return CFHeaderRecord(
      numberOfConditionalFormats: _rules.length,
      enclosingCellRange: enclosing,
      cellRanges: rangeList,
    );
  }

  List<HSSFConditionalFormattingRule> get rules => _rules;

  @override
  List<CellRangeAddress> get formattingRanges => List.unmodifiable(_ranges);

  @override
  void setFormattingRanges(List<CellRangeAddress> ranges) {
    _ranges = List.of(ranges);
  }

  @override
  int get numberOfRules => _rules.length;

  @override
  HSSFConditionalFormattingRule getRule(int idx) => _rules[idx];

  @override
  void setRule(int idx, ConditionalFormattingRule rule) {
    if (rule is HSSFConditionalFormattingRule) {
      _rules[idx] = rule;
    }
  }

  @override
  void addRule(ConditionalFormattingRule rule) {
    if (rule is HSSFConditionalFormattingRule) {
      _rules.add(rule);
    }
  }
}

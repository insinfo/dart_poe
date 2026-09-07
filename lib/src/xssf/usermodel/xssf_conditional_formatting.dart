// Port of org.apache.poi.xssf.usermodel.XSSFConditionalFormatting
library;

import '../../common/xml/dom.dart';
import '../../ss/usermodel/conditional_formatting.dart';
import '../../ss/usermodel/conditional_formatting_rule.dart';
import '../../ss/util/cell_range_address.dart';
import 'xssf_conditional_formatting_rule.dart';

class XSSFConditionalFormatting implements ConditionalFormatting {
  List<CellRangeAddress> _ranges;
  final List<XSSFConditionalFormattingRule> _rules;

  XSSFConditionalFormatting(
    List<CellRangeAddress> ranges, [
    List<XSSFConditionalFormattingRule>? rules,
  ])  : _ranges = List.of(ranges),
        _rules = rules != null ? List.of(rules) : [];

  factory XSSFConditionalFormatting.fromXml(XmlElement el) {
    final sqref = el.getAttribute('sqref') ?? '';
    final rangeList = CellRangeAddressList.fromSqref(sqref);

    final rules = <XSSFConditionalFormattingRule>[];
    for (final cfRuleEl in el.childrenNamed('cfRule')) {
      rules.add(XSSFConditionalFormattingRule.fromXml(cfRuleEl));
    }

    return XSSFConditionalFormatting(rangeList.ranges, rules);
  }

  XmlElement toXmlNode() {
    final sqref = _ranges.map((r) => r.formatAsString()).join(' ');
    final attrs = [XmlAttribute('sqref', sqref)];

    final children = <XmlNode>[];
    for (var i = 0; i < _rules.length; i++) {
      final rule = _rules[i];
      if (rule.priority <= 0) rule.priority = i + 1;
      children.add(rule.toXmlNode());
    }

    return XmlElement('conditionalFormatting', attrs, children);
  }

  @override
  List<CellRangeAddress> get formattingRanges => List.unmodifiable(_ranges);

  @override
  void setFormattingRanges(List<CellRangeAddress> ranges) {
    _ranges = List.of(ranges);
  }

  @override
  int get numberOfRules => _rules.length;

  @override
  XSSFConditionalFormattingRule getRule(int idx) => _rules[idx];

  @override
  void setRule(int idx, ConditionalFormattingRule rule) {
    if (rule is XSSFConditionalFormattingRule) {
      _rules[idx] = rule;
    }
  }

  @override
  void addRule(ConditionalFormattingRule rule) {
    if (rule is XSSFConditionalFormattingRule) {
      _rules.add(rule);
    }
  }
}

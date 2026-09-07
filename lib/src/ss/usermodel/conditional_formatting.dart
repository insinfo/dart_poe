// Port of org.apache.poi.ss.usermodel.ConditionalFormatting
library;

import '../util/cell_range_address.dart';
import 'conditional_formatting_rule.dart';

abstract class ConditionalFormatting {
  List<CellRangeAddress> get formattingRanges;
  void setFormattingRanges(List<CellRangeAddress> ranges);

  int get numberOfRules;
  ConditionalFormattingRule getRule(int idx);
  void setRule(int idx, ConditionalFormattingRule rule);
  void addRule(ConditionalFormattingRule rule);
}

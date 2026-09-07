import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('Conditional Formatting (XSSF & HSSF)', () {
    test('XSSF conditional formatting roundtrip with rules, colorScale, dataBar, iconSet', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('ConditionalFormatting');

      final cfHelper = sheet.getSheetConditionalFormatting();

      // 1. CellIs rule
      final rule1 = cfHelper.createConditionalFormattingRule(
        ComparisonOperator.between,
        '50',
        '100',
      );

      // 2. Formula rule
      final rule2 = cfHelper.createConditionalFormattingFormulaRule('A1>10');

      // 3. Color scale rule (3 colors)
      final rule3 = cfHelper.createColorScaleRule(
        colors: ['FFFF0000', 'FFFFFF00', 'FF00FF00'],
      );

      // 4. Data bar rule
      final rule4 = cfHelper.createDataBarRule(color: 'FF4F81BD');

      // 5. Icon set rule
      final rule5 = cfHelper.createIconSetRule(iconSet: '3Arrows');

      final regions = [
        CellRangeAddress(1, 20, 0, 2), // A2:C21
        CellRangeAddress(25, 30, 0, 2), // A26:C31
      ];

      final idx = cfHelper.addConditionalFormatting(
        regions,
        [rule1, rule2, rule3, rule4, rule5],
      );
      expect(idx, 0);
      expect(cfHelper.numConditionalFormattings, 1);

      final bytes = wb.saveToBytes();
      expect(bytes, isNotEmpty);

      // Reabrir via WorkbookFactory
      final openedWb = WorkbookFactory.create(bytes);
      expect(openedWb, isA<XSSFWorkbook>());
      final openedSheet = openedWb.getSheet('ConditionalFormatting');
      expect(openedSheet, isNotNull);

      final openedCFHelper = openedSheet!.getSheetConditionalFormatting();
      expect(openedCFHelper.numConditionalFormattings, 1);

      final cf = openedCFHelper.getConditionalFormattingAt(0)!;
      expect(cf.formattingRanges.length, 2);
      expect(cf.formattingRanges[0].formatAsString(), 'A2:C21');
      expect(cf.formattingRanges[1].formatAsString(), 'A26:C31');
      expect(cf.numberOfRules, 5);

      // Regra 1: cellIs
      final r1 = cf.getRule(0);
      expect(r1.conditionType, ConditionType.cellValueIs);
      expect(r1.comparisonOperator, ComparisonOperator.between);
      expect(r1.formula1, '50');
      expect(r1.formula2, '100');

      // Regra 2: formula
      final r2 = cf.getRule(1);
      expect(r2.conditionType, ConditionType.formula);
      expect(r2.formula1, 'A1>10');

      // Regra 3: colorScale
      final r3 = cf.getRule(2);
      expect(r3.conditionType, ConditionType.colorScale);
      expect(r3.colorScaleFormatting, isNotNull);
      expect(r3.colorScaleFormatting!.colors, ['FFFF0000', 'FFFFFF00', 'FF00FF00']);

      // Regra 4: dataBar
      final r4 = cf.getRule(3);
      expect(r4.conditionType, ConditionType.dataBar);
      expect(r4.dataBarFormatting, isNotNull);
      expect(r4.dataBarFormatting!.color, 'FF4F81BD');

      // Regra 5: iconSet
      final r5 = cf.getRule(4);
      expect(r5.conditionType, ConditionType.iconSet);
      expect(r5.iconSetFormatting, isNotNull);
      expect(r5.iconSetFormatting!.iconSet, '3Arrows');
    });

    test('HSSF conditional formatting roundtrip (CFHeaderRecord + CFRuleRecord)', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('ConditionalFormatting');

      final cfHelper = sheet.getSheetConditionalFormatting();

      final rule1 = cfHelper.createConditionalFormattingRule(
        ComparisonOperator.greaterThan,
        '20',
      );

      final rule2 = cfHelper.createConditionalFormattingFormulaRule('MOD(ROW(),2)=0');

      final regions = [
        CellRangeAddress(0, 10, 0, 1), // A1:B11
      ];

      final idx = cfHelper.addConditionalFormatting(regions, [rule1, rule2]);
      expect(idx, 0);
      expect(cfHelper.numConditionalFormattings, 1);

      final bytes = wb.saveToBytes();
      expect(bytes, isNotEmpty);

      // Reabrir via WorkbookFactory
      final openedWb = WorkbookFactory.create(bytes);
      expect(openedWb, isA<HSSFWorkbook>());
      final openedSheet = openedWb.getSheet('ConditionalFormatting');
      expect(openedSheet, isNotNull);

      final openedCFHelper = openedSheet!.getSheetConditionalFormatting();
      expect(openedCFHelper.numConditionalFormattings, 1);

      final cf = openedCFHelper.getConditionalFormattingAt(0)!;
      expect(cf.formattingRanges.length, 1);
      expect(cf.formattingRanges[0].formatAsString(), 'A1:B11');
      expect(cf.numberOfRules, 2);

      final r1 = cf.getRule(0);
      expect(r1.conditionType, ConditionType.cellValueIs);
      expect(r1.comparisonOperator, ComparisonOperator.greaterThan);
      expect(r1.formula1, '20');

      final r2 = cf.getRule(1);
      expect(r2.conditionType, ConditionType.formula);
      expect(r2.formula1, 'MOD(ROW(),2)=0');
    });
  });
}

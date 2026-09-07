import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('Data Validation (XSSF & HSSF)', () {
    test('XSSF data validation write and read roundtrip', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Validations');

      final helper = sheet.getDataValidationHelper();

      // 1. Explicit list validation
      final listConstraint = helper.createExplicitListConstraint(['Alpha', 'Beta', 'Gamma']);
      final listRegion = CellRangeAddressList.fromCellRangeAddress(CellRangeAddress(1, 10, 0, 0)); // A2:A11
      final listValidation = helper.createValidation(listConstraint, listRegion)
        ..suppressDropDownArrow = false
        ..emptyCellAllowed = true
        ..createPromptBox('Escolha', 'Selecione uma opção')
        ..createErrorBox('Erro', 'Valor inválido!');
      sheet.addValidationData(listValidation);

      // 2. Integer constraint (between 10 and 100)
      final intConstraint = helper.createIntegerConstraint(OperatorType.between, '10', '100');
      final intRegion = CellRangeAddressList.fromCellRangeAddress(CellRangeAddress(1, 10, 1, 1)); // B2:B11
      final intValidation = helper.createValidation(intConstraint, intRegion)
        ..errorStyle = ErrorStyle.warning
        ..createErrorBox('Aviso', 'Número fora do intervalo 10-100');
      sheet.addValidationData(intValidation);

      // 3. Custom formula constraint
      final customConstraint = helper.createCustomConstraint('ISNUMBER(C1)');
      final customRegion = CellRangeAddressList.fromCellRangeAddress(CellRangeAddress(1, 10, 2, 2)); // C2:C11
      final customValidation = helper.createValidation(customConstraint, customRegion);
      sheet.addValidationData(customValidation);

      expect(sheet.getDataValidations().length, 3);

      final bytes = wb.saveToBytes();
      expect(bytes, isNotEmpty);

      // Reabrir via WorkbookFactory
      final openedWb = WorkbookFactory.create(bytes);
      expect(openedWb, isA<XSSFWorkbook>());
      final openedSheet = openedWb.getSheet('Validations');
      expect(openedSheet, isNotNull);

      final validations = openedSheet!.getDataValidations();
      expect(validations.length, 3);

      // Verificar 1: lista
      final v1 = validations[0];
      expect(v1.validationConstraint.validationType, ValidationType.list);
      expect(v1.validationConstraint.explicitListValues, ['Alpha', 'Beta', 'Gamma']);
      expect(v1.promptBoxTitle, 'Escolha');
      expect(v1.promptBoxText, 'Selecione uma opção');
      expect(v1.errorBoxTitle, 'Erro');
      expect(v1.errorBoxText, 'Valor inválido!');
      expect(v1.regions.ranges.first.formatAsString(), 'A2:A11');

      // Verificar 2: inteiro
      final v2 = validations[1];
      expect(v2.validationConstraint.validationType, ValidationType.integer);
      expect(v2.validationConstraint.operator, OperatorType.between);
      expect(v2.validationConstraint.formula1, '10');
      expect(v2.validationConstraint.formula2, '100');
      expect(v2.errorStyle, ErrorStyle.warning);
      expect(v2.errorBoxTitle, 'Aviso');

      // Verificar 3: custom
      final v3 = validations[2];
      expect(v3.validationConstraint.validationType, ValidationType.formula);
      expect(v3.validationConstraint.formula1, 'ISNUMBER(C1)');
    });

    test('HSSF data validation write and read roundtrip (BIFF8)', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Validations');

      final helper = sheet.getDataValidationHelper();

      // 1. Explicit list validation
      final listConstraint = helper.createExplicitListConstraint(['Sim', 'Não']);
      final listRegion = CellRangeAddressList.fromCellRangeAddress(CellRangeAddress(0, 5, 0, 0)); // A1:A6
      final listValidation = helper.createValidation(listConstraint, listRegion)
        ..createPromptBox('Pergunta', 'Responda com Sim ou Não')
        ..createErrorBox('Invalido', 'Apenas Sim ou Não são permitidos');
      sheet.addValidationData(listValidation);

      // 2. Integer constraint
      final intConstraint = helper.createIntegerConstraint(OperatorType.greaterThan, '5');
      final intRegion = CellRangeAddressList.fromCellRangeAddress(CellRangeAddress(0, 5, 1, 1)); // B1:B6
      final intValidation = helper.createValidation(intConstraint, intRegion)
        ..errorStyle = ErrorStyle.info;
      sheet.addValidationData(intValidation);

      expect(sheet.getDataValidations().length, 2);

      final bytes = wb.saveToBytes();
      expect(bytes, isNotEmpty);

      // Reabrir via WorkbookFactory
      final openedWb = WorkbookFactory.create(bytes);
      expect(openedWb, isA<HSSFWorkbook>());
      final openedSheet = openedWb.getSheet('Validations');
      expect(openedSheet, isNotNull);

      final validations = openedSheet!.getDataValidations();
      expect(validations.length, 2);

      final v1 = validations[0];
      expect(v1.validationConstraint.validationType, ValidationType.list);
      expect(v1.validationConstraint.explicitListValues, ['Sim', 'Não']);
      expect(v1.promptBoxTitle, 'Pergunta');
      expect(v1.promptBoxText, 'Responda com Sim ou Não');
      expect(v1.errorBoxTitle, 'Invalido');
      expect(v1.errorBoxText, 'Apenas Sim ou Não são permitidos');

      final v2 = validations[1];
      expect(v2.validationConstraint.validationType, ValidationType.integer);
      expect(v2.validationConstraint.operator, OperatorType.greaterThan);
      expect(v2.errorStyle, ErrorStyle.info);
    });
  });
}

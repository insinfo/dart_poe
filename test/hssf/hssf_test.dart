// Testes da Fase 8.10b — HSSF / BIFF8 (Planilhas legadas .xls)

import 'dart:io';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('HSSF / BIFF8 (.xls legado)', () {
    test('le .xls reais do POI (POIFS/CFB + records BIFF)', () {
      // Valida o leitor OLE2/CFB e o parser de records contra arquivos Excel
      // genuinos (fidelidade ao BIFF real, nao apenas round-trip proprio).
      final casos = {
        '1900DateWindowing.xls': ['Sheet1', 'Sheet2', 'Sheet3'],
        '3dFormulas.xls': ['Sheet1', 'S2', 'Sh3'],
      };
      casos.forEach((arquivo, nomesEsperados) {
        final path = 'referencias/poi/test-data/spreadsheet/$arquivo';
        if (!File(path).existsSync()) return; // pula se as referencias faltarem
        final bytes = File(path).readAsBytesSync();
        final wb = WorkbookFactory.create(bytes);
        expect(wb, isA<HSSFWorkbook>(), reason: arquivo);
        expect(wb.numberOfSheets, nomesEsperados.length, reason: arquivo);
        for (var i = 0; i < nomesEsperados.length; i++) {
          expect(wb.getSheetAt(i).sheetName, nomesEsperados[i], reason: arquivo);
        }
      });
    });

    test('cria HSSFWorkbook, adiciona dados, salva em bytes .xls e reabre via HSSFWorkbook', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Relatório');
      
      final row0 = sheet.createRow(0);
      row0.createCell(0).setCellValue('Código');
      row0.createCell(1).setCellValue('Valor');

      final row1 = sheet.createRow(1);
      row1.createCell(0).setCellValue(101.0);
      row1.createCell(1).setCellValue(450.50);

      final row2 = sheet.createRow(2);
      row2.createCell(0).setCellValue('Total');
      row2.createCell(1).cellFormula = 'SUM(B2:B2)';

      final xlsBytes = wb.saveToBytes();
      expect(xlsBytes.isNotEmpty, isTrue);

      final wb2 = HSSFWorkbook.fromBytes(xlsBytes);
      expect(wb2.numberOfSheets, 1);
      final sheet2 = wb2.getSheetAt(0);
      expect(sheet2.sheetName, 'Relatório');

      expect(sheet2.getRow(0)!.getCell(0)!.stringCellValue, 'Código');
      expect(sheet2.getRow(0)!.getCell(1)!.stringCellValue, 'Valor');

      expect(sheet2.getRow(1)!.getCell(0)!.numericCellValue, 101.0);
      expect(sheet2.getRow(1)!.getCell(1)!.numericCellValue, 450.50);

      expect(sheet2.getRow(2)!.getCell(0)!.stringCellValue, 'Total');
    });

    test('round-trip completo: estilo (fonte negrito+cor) e formula sobrevivem a saveToBytes/fromBytes', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Dados');

      final font = wb.createFont()
        ..bold = true
        ..colorArgb = 'FFFF0000'; // vermelho
      final style = wb.createCellStyle()..setFont(font);

      final row0 = sheet.createRow(0);
      final styledCell = row0.createCell(0)..setCellValue(10.0);
      styledCell.cellStyle = style;
      row0.createCell(1).setCellValue(20.0);

      final row1 = sheet.createRow(1);
      row1.createCell(0).cellFormula = 'A1+B1';

      final xlsBytes = wb.saveToBytes();
      final wb2 = HSSFWorkbook.fromBytes(xlsBytes);
      final sheet2 = wb2.getSheetAt(0);

      // Formula preservada como STRING (nao apenas o valor cacheado).
      final formulaCell = sheet2.getRow(1)!.getCell(0)!;
      expect(formulaCell.cellType, CellType.formula);
      expect(formulaCell.cellFormula, 'A1+B1');

      // Estilo (fonte negrito + cor) preservado via indice de XF/Font.
      final reloadedStyledCell = sheet2.getRow(0)!.getCell(0)!;
      final reloadedStyle = reloadedStyledCell.cellStyle;
      expect(reloadedStyle, isNotNull);
      final reloadedFont = HSSFFont(wb2.stylesTable, reloadedStyle!.fontIndex);
      expect(reloadedFont.bold, isTrue);
      expect(reloadedFont.colorArgb, 'FFFF0000');
    });

    test('WorkbookFactory.create identifica e abre .xls e .xlsx transparentemente', () {
      final xlsWb = HSSFWorkbook();
      xlsWb.createSheet('PlanXLS').createRow(0).createCell(0).setCellValue('Dados XLS');
      final xlsBytes = xlsWb.saveToBytes();

      final xlsxWb = XSSFWorkbook();
      xlsxWb.createSheet('PlanXLSX').createRow(0).createCell(0).setCellValue('Dados XLSX');
      final xlsxBytes = xlsxWb.saveToBytes();

      final reabertoXls = WorkbookFactory.create(xlsBytes);
      expect(reabertoXls, isA<HSSFWorkbook>());
      expect(reabertoXls.getSheetAt(0).sheetName, 'PlanXLS');
      expect(reabertoXls.getSheetAt(0).getRow(0)!.getCell(0)!.stringCellValue, 'Dados XLS');

      final reabertoXlsx = WorkbookFactory.create(xlsxBytes);
      expect(reabertoXlsx, isA<XSSFWorkbook>());
      expect(reabertoXlsx.getSheetAt(0).sheetName, 'PlanXLSX');
      expect(reabertoXlsx.getSheetAt(0).getRow(0)!.getCell(0)!.stringCellValue, 'Dados XLSX');
    });

    test('round-trip de booleano, erro, merges, larguras de coluna e freeze panes em .xls', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Formatacao');

      // 1. Células booleana e de erro
      final row0 = sheet.createRow(0);
      row0.createCell(0).setCellValue(true);
      row0.createCell(1).setCellValue(false);
      row0.createCell(2).setCellValue(const ErrorValue('#VALUE!'));

      // 2. Largura de coluna
      sheet.defaultColumnWidth = 10;
      sheet.setColumnWidth(0, 15.5);
      sheet.setColumnWidth(2, 20.0);

      // 3. Mesclagem de células
      sheet.addMergedRegion(CellRangeAddress(1, 2, 0, 3)); // A2:D3

      // 4. Configurações visuais (linhas de grade e congelamento)
      sheet.displayGridlines = false;
      sheet.createFreezePane(1, 2);

      // Salva e recarrega
      final bytes = wb.saveToBytes();
      final reloaded = HSSFWorkbook.fromBytes(bytes);
      final rSheet = reloaded.getSheetAt(0);

      // Verificações
      expect(rSheet.getRow(0)!.getCell(0)!.cellType, CellType.boolean);
      expect(rSheet.getRow(0)!.getCell(0)!.booleanCellValue, isTrue);

      expect(rSheet.getRow(0)!.getCell(1)!.cellType, CellType.boolean);
      expect(rSheet.getRow(0)!.getCell(1)!.booleanCellValue, isFalse);

      expect(rSheet.getRow(0)!.getCell(2)!.cellType, CellType.error);

      expect(rSheet.getColumnWidth(0), closeTo(15.5, 0.1));
      expect(rSheet.getColumnWidth(2), closeTo(20.0, 0.1));

      expect(rSheet.mergedRegions.length, 1);
      expect(rSheet.mergedRegions[0].formatAsString(), 'A2:D3');

      expect(rSheet.displayGridlines, isFalse);
      expect(rSheet.freezePaneColSplit, 1);
      expect(rSheet.freezePaneRowSplit, 2);
    });

    test('HSSFFormulaEvaluator: avalia fórmulas matemáticas e de texto em HSSFWorkbook', () {
      final wb = HSSFWorkbook();
      final sheet = wb.createSheet('Calculo');

      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue(10.0); // A1
      r0.createCell(1).setCellValue(25.0); // B1

      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue('Dart'); // A2
      r1.createCell(1).setCellValue('Excel'); // B2

      final r2 = sheet.createRow(2);
      final fMath = r2.createCell(0)..cellFormula = 'A1+B1*2'; // 10 + 50 = 60
      final fText = r2.createCell(1)..cellFormula = 'CONCATENATE(A2, " ", B2)'; // "Dart Excel"

      final evaluator = HSSFFormulaEvaluator(wb);

      // Avaliação sob demanda
      final resMath = evaluator.evaluate(fMath);
      expect(resMath, isA<NumberValue>());
      expect((resMath as NumberValue).value, 60.0);

      final resText = evaluator.evaluate(fText);
      expect(resText, isA<TextValue>());
      expect((resText as TextValue).value, 'Dart Excel');

      // evaluateAll popula as células com FormulaValue(formula, cached)
      evaluator.evaluateAll();
      expect(fMath.numericCellValue, 60.0);

      // Salva em bytes e confere se a fórmula de texto é gravada com StringRecord
      final bytes = wb.saveToBytes();
      final reloaded = HSSFWorkbook.fromBytes(bytes);
      final rSheet = reloaded.getSheetAt(0);

      final reloadedTextFormula = rSheet.getRow(2)!.getCell(1)!;
      expect(reloadedTextFormula.cellType, CellType.formula);
      expect(reloadedTextFormula.cellFormula, 'CONCATENATE(A2," ",B2)');
      final cachedVal = reloadedTextFormula.value;
      expect(cachedVal, isA<FormulaValue>());
      expect((cachedVal as FormulaValue).cached, isA<TextValue>());
      expect(((cachedVal).cached as TextValue).value, 'Dart Excel');
    });
  });
}

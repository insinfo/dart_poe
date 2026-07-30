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
  });
}

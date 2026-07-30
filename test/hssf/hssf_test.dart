// Testes da Fase 8.10b — HSSF / BIFF8 (Planilhas legadas .xls)

import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('HSSF / BIFF8 (.xls legado)', () {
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

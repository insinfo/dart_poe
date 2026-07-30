// MILESTONE MVP (Fase 8.4): criar -> salvar -> reabrir XLSX; ler .xlsx real do
// POI; estilos basicos e datas.
import 'dart:io';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XLSX round-trip (criar -> salvar -> reabrir)', () {
    test('valores: numero, texto, bool, formula', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Dados');
      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue('Nome');
      r0.createCell(1).setCellValue('Idade');
      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue('Ana');
      r1.createCell(1).setCellValue(30.0);
      final r2 = sheet.createRow(2);
      r2.createCell(0).setCellValue(true);
      r2.createCell(1).cellFormula = 'B2*2';

      final bytes = wb.saveToBytes();
      expect(bytes.sublist(0, 2), [0x50, 0x4b]); // assinatura ZIP

      final wb2 = WorkbookFactory.create(bytes) as XSSFWorkbook;
      final s = wb2.getSheet('Dados')!;
      expect(s.getRow(0)!.getCell(0)!.stringCellValue, 'Nome');
      expect(s.getRow(1)!.getCell(0)!.stringCellValue, 'Ana');
      expect(s.getRow(1)!.getCell(1)!.numericCellValue, 30.0);
      expect(s.getRow(2)!.getCell(0)!.booleanCellValue, true);
      expect(s.getRow(2)!.getCell(1)!.cellFormula, 'B2*2');
    });

    test('shared strings deduplica', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('S');
      for (var i = 0; i < 100; i++) {
        s.createRow(i).createCell(0).setCellValue('repetido');
      }
      expect(wb.sharedStrings.uniqueCount, 1);
      final wb2 = WorkbookFactory.create(wb.saveToBytes()) as XSSFWorkbook;
      expect(wb2.sharedStrings.uniqueCount, 1);
      expect(wb2.getSheetAt(0).getRow(50)!.getCell(0)!.stringCellValue,
          'repetido');
    });

    test('estilos: fonte negrito + cor + numero formatado', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('S');
      final font = wb.createFont()
        ..bold = true
        ..fontHeightInPoints = 14
        ..colorArgb = 'FFFF0000';
      final style = wb.createCellStyle()
        ..setFont(font)
        ..dataFormat = wb.createDataFormat('#,##0.00')
        ..alignment = HorizontalAlignment.center;
      final cell = s.createRow(0).createCell(0)
        ..setCellValue(1234.5);
      cell.cellStyle = style;

      final wb2 = WorkbookFactory.create(wb.saveToBytes()) as XSSFWorkbook;
      final c2 = wb2.getSheetAt(0).getRow(0)!.getCell(0)!;
      expect(c2.numericCellValue, 1234.5);
      final st = c2.cellStyle!;
      expect(st.dataFormatString, '#,##0.00');
      expect(st.alignment, HorizontalAlignment.center);
      final f = wb2.stylesTable.fonts[st.fontIndex];
      expect(f.bold, true);
      expect(f.size, 14);
      expect(f.colorArgb, 'FFFF0000');
    });

    test('data via DateTime round-trip', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('S');
      final d = DateTime.utc(2026, 7, 29);
      s.createRow(0).createCell(0).setCellValue(d);

      final wb2 = WorkbookFactory.create(wb.saveToBytes()) as XSSFWorkbook;
      final c = wb2.getSheetAt(0).getRow(0)!.getCell(0)!;
      expect(c.isDateFormatted, true);
      expect(c.dateCellValue, d);
      expect(c.value, isA<DateValue>());
    });

    test('merges e larguras de coluna', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('S');
      s.createRow(0).createCell(0).setCellValue('titulo');
      s.addMergedRegion(CellRangeAddress.valueOf('A1:C1'));
      s.setColumnWidth(0, 20);

      final wb2 = WorkbookFactory.create(wb.saveToBytes()) as XSSFWorkbook;
      final s2 = wb2.getSheetAt(0);
      expect(s2.mergedRegions.single.formatAsString(), 'A1:C1');
      expect(s2.getColumnWidth(0), 20);
    });
  });

  group('Leitura de .xlsx real do POI', () {
    test('47889.xlsx (3 sheets, str + numeros)', () {
      final path =
          r'referencias/poi/test-data/spreadsheet/47889.xlsx';
      final bytes = File(path).readAsBytesSync();
      final wb = WorkbookFactory.create(bytes) as XSSFWorkbook;
      expect(wb.numberOfSheets, 3);
      final s1 = wb.getSheet('Sheet1')!;
      // linha 1: a, b, c (t="str")
      expect(s1.getRow(0)!.getCell(0)!.stringCellValue, 'a');
      expect(s1.getRow(0)!.getCell(2)!.stringCellValue, 'c');
      // linha 2: 1, 5, 8 (numericos)
      expect(s1.getRow(1)!.getCell(0)!.numericCellValue, 1);
      expect(s1.getRow(1)!.getCell(1)!.numericCellValue, 5);
      expect(s1.getRow(1)!.getCell(2)!.numericCellValue, 8);
    });
  });
}

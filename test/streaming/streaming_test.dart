// Fase 8.6: streaming de escrita (SXSSF) e leitura por eventos (XSSFReader).
import 'dart:io';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('SXSSF escrita de planilhas grandes', () {
    test('5000 linhas x 5 colunas: escreve, reabre e confere', () async {
      final wb = SXSSFWorkbook(rowAccessWindowSize: 100);
      final s = wb.createSheet('Grande');
      for (var r = 0; r < 5000; r++) {
        final row = s.createRow(r);
        row.createCell(0).setCellValue('linha $r');
        row.createCell(1).setCellValue(r.toDouble());
        row.createCell(2).setCellValue(r % 2 == 0);
        row.createCell(3).setCellValue(r * 1.5);
        row.createCell(4).setCellValue('const'); // shared string dedup
      }
      final bytes = await wb.writeToBytes();
      expect(bytes.sublist(0, 2), [0x50, 0x4b]);

      // reabre no caminho DOM e confere amostras
      final wb2 = WorkbookFactory.create(bytes) as XSSFWorkbook;
      final s2 = wb2.getSheetAt(0);
      expect(s2.getRow(0)!.getCell(0)!.stringCellValue, 'linha 0');
      expect(s2.getRow(4999)!.getCell(1)!.numericCellValue, 4999);
      expect(s2.getRow(2500)!.getCell(2)!.booleanCellValue, true);
      expect(s2.getRow(2501)!.getCell(2)!.booleanCellValue, false);
      expect(s2.getRow(100)!.getCell(3)!.numericCellValue, 150);
      expect(s2.getRow(4999)!.getCell(4)!.stringCellValue, 'const');
      // dedup: uma unica string "const" + as 5000 "linha N" unicas
      expect(wb2.sharedStrings.uniqueCount, 5001);
    });

    test('memoria limitada: janela nao retem todas as linhas', () async {
      final wb = SXSSFWorkbook(rowAccessWindowSize: 10);
      final s = wb.createSheet('S');
      for (var r = 0; r < 1000; r++) {
        s.createRow(r).createCell(0).setCellValue(r.toDouble());
      }
      // linhas antigas ja descarregadas: acesso deve falhar
      expect(s.getRow(0), isNull);
      final bytes = await wb.writeToBytes();
      final wb2 = WorkbookFactory.create(bytes) as XSSFWorkbook;
      expect(wb2.getSheetAt(0).getRow(999)!.getCell(0)!.numericCellValue, 999);
      expect(wb2.getSheetAt(0).physicalNumberOfRows, 1000);
    });

    test('cria linha fora de ordem lanca erro', () {
      final wb = SXSSFWorkbook(rowAccessWindowSize: 5);
      final s = wb.createSheet('S');
      for (var r = 0; r < 20; r++) {
        s.createRow(r).createCell(0).setCellValue(r.toDouble());
      }
      expect(() => s.createRow(0), throwsStateError);
    });
  });

  group('XSSFReader leitura por eventos', () {
    test('le todas as linhas via callback sem materializar DOM', () async {
      // gera um arquivo com SXSSF e le por eventos
      final wb = SXSSFWorkbook();
      final s = wb.createSheet('Dados');
      for (var r = 0; r < 2000; r++) {
        final row = s.createRow(r);
        row.createCell(0).setCellValue('item$r');
        row.createCell(1).setCellValue(r.toDouble());
      }
      final bytes = await wb.writeToBytes();

      final reader = XSSFReader.fromBytes(bytes);
      expect(reader.sheets.map((e) => e.name), ['Dados']);

      var count = 0;
      double soma = 0;
      String? primeiro;
      String? ultimo;
      reader.parseSheet('Dados', (rowIndex, cells) {
        count++;
        final textCell = cells[0];
        final numCell = cells[1];
        if (rowIndex == 0) primeiro = textCell.stringValue;
        ultimo = textCell.stringValue;
        soma += numCell.numericValue ?? 0;
      });

      expect(count, 2000);
      expect(primeiro, 'item0');
      expect(ultimo, 'item1999');
      expect(soma, 1999 * 2000 / 2); // soma 0..1999
    });

    test('le .xlsx real do POI por eventos', () {
      final bytes = File('referencias/poi/test-data/spreadsheet/47889.xlsx')
          .readAsBytesSync();
      final reader = XSSFReader.fromBytes(bytes);
      final rows = <int, List<StreamingCell>>{};
      reader.parseSheet('Sheet1', (i, cells) => rows[i] = cells);
      expect(rows[0]!.map((c) => c.stringValue).toList(), ['a', 'b', 'c']);
      expect(rows[1]!.map((c) => c.numericValue).toList(), [1, 5, 8]);
    });
  });
}

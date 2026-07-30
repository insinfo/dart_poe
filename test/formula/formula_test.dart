// Fase 8.7: parser (round-trip) + avaliacao de formulas.
import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('parser + renderer (round-trip)', () {
    String rt(String f) => exprToFormula(parseFormula(f));
    test('preserva estrutura e precedencia', () {
      expect(rt('1+2*3'), '1+2*3');
      expect(rt('(1+2)*3'), '(1+2)*3');
      expect(rt('A1+B2'), 'A1+B2');
      expect(rt(r'$A$1'), r'$A$1');
      expect(rt('SUM(A1:A10)'), 'SUM(A1:A10)');
      expect(rt('IF(A1>0,"pos","neg")'), 'IF(A1>0,"pos","neg")');
      expect(rt('Sheet2!B3'), 'Sheet2!B3');
    });
  });

  group('avaliacao sobre workbook', () {
    XSSFWorkbook build() {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('Sheet1');
      s.createRow(0).createCell(0).setCellValue(10.0); // A1
      s.getRow(0)!.createCell(1).setCellValue(20.0); // B1
      s.getRow(0)!.createCell(2).setCellValue(30.0); // C1
      s.createRow(1).createCell(0).setCellValue(5.0); // A2
      return wb;
    }

    double num_(String f) {
      final wb = build();
      final cell = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = f;
      final v = XSSFFormulaEvaluator(wb).evaluate(cell);
      return (v as NumberValue).value;
    }

    test('aritmetica e refs', () {
      expect(num_('A1+B1'), 30);
      expect(num_('A1*B1'), 200);
      expect(num_('(A1+B1)/A2'), 6);
      expect(num_('2^3^2'), 64); // Excel: '^' associa a esquerda -> (2^3)^2
    });

    test('agregacoes com range', () {
      expect(num_('SUM(A1:C1)'), 60);
      expect(num_('AVERAGE(A1:C1)'), 20);
      expect(num_('MAX(A1:C1)'), 30);
      expect(num_('MIN(A1:C1)'), 10);
      expect(num_('COUNT(A1:C1)'), 3);
    });

    test('logicas e IF', () {
      expect(num_('IF(A1>B1,1,2)'), 2);
      expect(num_('IF(AND(A1>0,B1>0),100,0)'), 100);
    });

    test('texto', () {
      final wb = build();
      final cell = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = 'CONCATENATE(UPPER("ab"),LEN("hello"))';
      final v = XSSFFormulaEvaluator(wb).evaluate(cell);
      expect((v as TextValue).value, 'AB5');
    });

    test('erros: divisao por zero e #N/A', () {
      final wb = build();
      final e = wb.getSheetAt(0).createRow(9).createCell(0)..cellFormula = 'A1/0';
      final v = XSSFFormulaEvaluator(wb).evaluate(e);
      expect((v as ErrorValue).code, '#DIV/0!');
    });

    test('IFERROR captura', () {
      expect(num_('IFERROR(A1/0,-1)'), -1);
    });

    test('formula dependente de outra formula', () {
      final wb = build();
      final s = wb.getSheetAt(0);
      s.createRow(2).createCell(0).cellFormula = 'A1+B1'; // A3 = 30
      final c = s.createRow(3).createCell(0)..cellFormula = 'A3*2'; // A4 = 60
      final v = XSSFFormulaEvaluator(wb).evaluate(c);
      expect((v as NumberValue).value, 60);
    });

    test('VLOOKUP', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('Sheet1');
      final data = [
        [1.0, 'um'],
        [2.0, 'dois'],
        [3.0, 'tres'],
      ];
      for (var r = 0; r < data.length; r++) {
        s.createRow(r)
          ..createCell(0).setCellValue(data[r][0])
          ..createCell(1).setCellValue(data[r][1]);
      }
      final c = s.createRow(5).createCell(0)
        ..cellFormula = 'VLOOKUP(2,A1:B3,2,FALSE)';
      final v = XSSFFormulaEvaluator(wb).evaluate(c);
      expect((v as TextValue).value, 'dois');
    });

    test('evaluateAll grava cache e round-trip preserva formula', () {
      final wb = build();
      final s = wb.getSheetAt(0);
      s.createRow(2).createCell(0).cellFormula = 'SUM(A1:C1)';
      XSSFFormulaEvaluator(wb).evaluateAll();
      final saved = wb.saveToBytes();
      final wb2 = WorkbookFactory.create(saved) as XSSFWorkbook;
      final c = wb2.getSheetAt(0).getRow(2)!.getCell(0)!;
      expect(c.cellFormula, 'SUM(A1:C1)');
      expect(c.numericCellValue, 60); // valor em cache preservado
    });

    test('Novas Funcoes — Datas & Horas', () {
      expect(num_('YEAR(DATE(2026,7,30))'), 2026);
      expect(num_('MONTH(DATE(2026,7,30))'), 7);
      expect(num_('DAY(DATE(2026,7,30))'), 30);
      expect(num_('HOUR(TIME(14,30,15))'), 14);
      expect(num_('MINUTE(TIME(14,30,15))'), 30);
      expect(num_('SECOND(TIME(14,30,15))'), 15);
      expect(num_('MONTH(EDATE(DATE(2026,1,15),3))'), 4);
    });

    test('Novas Funcoes — Matematica Condicional & Trig', () {
      expect(num_('SUMIF(A1:C1,">15")'), 50); // 20 + 30
      expect(num_('COUNTIF(A1:C1,">=20")'), 2); // 20, 30
      expect(num_('AVERAGEIF(A1:C1,">10")'), 25); // (20+30)/2
      expect(num_('CEILING(14.2,5)'), 15);
      expect(num_('FLOOR(14.8,5)'), 10);
      expect(num_('TRUNC(14.897,2)'), 14.89);
      expect(num_('SIGN(-42)'), -1);
      expect(num_('DEGREES(PI())'), 180);
      expect(num_('RADIANS(180)'), closeTo(3.14159, 0.001));
      expect(num_('SIN(0)'), 0);
      expect(num_('COS(0)'), 1);
    });

    test('Novas Funcoes — Texto', () {
      final wb = build();
      final eval = XSSFFormulaEvaluator(wb);
      
      final c1 = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = 'REPLACE("abcdef",2,3,"XYZ")';
      expect((eval.evaluate(c1) as TextValue).value, 'aXYZef');

      final c2 = wb.getSheetAt(0).createRow(9).createCell(1)
        ..cellFormula = 'SUBSTITUTE("banana","a","o")';
      expect((eval.evaluate(c2) as TextValue).value, 'bonono');

      final c3 = wb.getSheetAt(0).createRow(9).createCell(2)
        ..cellFormula = 'REPT("A",3)';
      expect((eval.evaluate(c3) as TextValue).value, 'AAA');

      expect(num_('FIND("c","abcdef")'), 3);
      expect(num_('SEARCH("DEF","abcdef")'), 4);
    });

    test('Novas Funcoes — Informacao, Logica & XLOOKUP', () {
      final wb = build();
      final eval = XSSFFormulaEvaluator(wb);

      final c1 = wb.getSheetAt(0).createRow(9).createCell(0)..cellFormula = 'ISNUMBER(A1)';
      expect((eval.evaluate(c1) as BoolValue).value, isTrue);

      final c2 = wb.getSheetAt(0).createRow(9).createCell(1)..cellFormula = 'ISBLANK(Z99)';
      expect((eval.evaluate(c2) as BoolValue).value, isTrue);

      final c3 = wb.getSheetAt(0).createRow(9).createCell(2)..cellFormula = 'ISERROR(A1/0)';
      expect((eval.evaluate(c3) as BoolValue).value, isTrue);

      expect(num_('CHOOSE(2,10,20,30)'), 20);

      final wb2 = XSSFWorkbook();
      final s2 = wb2.createSheet('Sheet1');
      s2.createRow(0)..createCell(0).setCellValue('A')..createCell(1).setCellValue(100.0);
      s2.createRow(1)..createCell(0).setCellValue('B')..createCell(1).setCellValue(200.0);
      s2.createRow(2)..createCell(0).setCellValue('C')..createCell(1).setCellValue(300.0);

      final c4 = s2.createRow(5).createCell(0)..cellFormula = 'XLOOKUP("B",A1:A3,B1:B3)';
      final v4 = XSSFFormulaEvaluator(wb2).evaluate(c4);
      expect((v4 as NumberValue).value, 200);
    });
  });
}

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

    String numErr(String f) {
      final wb = build();
      final cell = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = f;
      final v = XSSFFormulaEvaluator(wb).evaluate(cell);
      return (v as ErrorValue).code;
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

    // ---- Fase seguinte: expansao do motor de formulas ----

    XSSFWorkbook buildStats() {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('Sheet1');
      const vals = [2.0, 4.0, 4.0, 4.0, 5.0, 5.0, 7.0, 9.0];
      for (var r = 0; r < vals.length; r++) {
        s.createRow(r).createCell(0).setCellValue(vals[r]);
      }
      return wb;
    }

    double numStats(String f) {
      final wb = buildStats();
      final cell = wb.getSheetAt(0).createRow(20).createCell(0)..cellFormula = f;
      final v = XSSFFormulaEvaluator(wb).evaluate(cell);
      return (v as NumberValue).value;
    }

    String errStats(String f) {
      final wb = buildStats();
      final cell = wb.getSheetAt(0).createRow(20).createCell(0)..cellFormula = f;
      final v = XSSFFormulaEvaluator(wb).evaluate(cell);
      return (v as ErrorValue).code;
    }

    test('Novas Funcoes — Estatistica (SUMPRODUCT/RANK/LARGE/SMALL/MEDIAN/VAR/STDEV)', () {
      // vals = [2,4,4,4,5,5,7,9]
      expect(numStats('SUMPRODUCT(A1:A8,A1:A8)'), 232); // soma dos quadrados
      expect(numStats('MEDIAN(A1:A8)'), 4.5);
      expect(numStats('LARGE(A1:A8,1)'), 9);
      expect(numStats('LARGE(A1:A8,2)'), 7);
      expect(numStats('SMALL(A1:A8,1)'), 2);
      expect(numStats('RANK(5,A1:A8,0)'), 3); // desc: 7,9 maiores -> rank 3
      expect(numStats('RANK(5,A1:A8,1)'), 5); // asc: 2,4,4,4 menores -> rank 5
      expect(numStats('VAR(A1:A8)'), closeTo(4.5714, 0.001));
      expect(numStats('VARP(A1:A8)'), 4);
      expect(numStats('STDEV(A1:A8)'), closeTo(2.1381, 0.001));
      expect(numStats('STDEVP(A1:A8)'), 2);

      // erros esperados
      expect(errStats('LARGE(A1:A8,100)'), '#NUM!');
      expect(errStats('SMALL(A1:A8,0)'), '#NUM!');
      expect(errStats('RANK(999,A1:A8)'), '#N/A');
    });

    test('COUNTBLANK', () {
      final wb = build();
      final s = wb.getSheetAt(0);
      final c = s.createRow(9).createCell(0)..cellFormula = 'COUNTBLANK(A1:A6)';
      final v = XSSFFormulaEvaluator(wb).evaluate(c);
      // A1,A2 preenchidas; A3..A6 em branco
      expect((v as NumberValue).value, 4);
    });

    test('Novas Funcoes — Matematica (GCD/LCM/COMBIN/FACT/LOG/LOG10/EXP/ATAN2)', () {
      expect(num_('GCD(12,18)'), 6);
      expect(num_('LCM(4,6)'), 12);
      expect(num_('COMBIN(5,2)'), 10);
      expect(num_('FACT(5)'), 120);
      expect(num_('LOG(100,10)'), 2);
      expect(num_('LOG10(1000)'), closeTo(3, 1e-9));
      expect(num_('EXP(0)'), 1);
      expect(num_('ATAN2(1,1)'), closeTo(0.785398, 0.0001));

      // erros esperados
      expect(numErr('GCD(-4,6)'), '#NUM!');
      expect(numErr('FACT(-1)'), '#NUM!');
    });

    test('Novas Funcoes — WEEKDAY & DATEDIF', () {
      // 01/01/2000 e um sabado (fato conhecido).
      expect(num_('WEEKDAY(DATE(2000,1,1))'), 7); // tipo1: domingo=1...sabado=7
      expect(num_('WEEKDAY(DATE(2000,1,1),2)'), 6); // tipo2: segunda=1...domingo=7
      expect(num_('WEEKDAY(DATE(2000,1,1),3)'), 5); // tipo3: segunda=0...domingo=6

      expect(num_('DATEDIF(DATE(2020,1,1),DATE(2026,7,30),"Y")'), 6);
      expect(num_('DATEDIF(DATE(2020,1,1),DATE(2026,7,30),"M")'), 78);
      expect(num_('DATEDIF(DATE(2020,1,1),DATE(2026,7,30),"MD")'), 29);
      expect(num_('DATEDIF(DATE(2020,1,1),DATE(2026,7,30),"YM")'), 6);
      expect(num_('DATEDIF(DATE(2020,1,1),DATE(2026,7,30),"YD")'), 210);
      final start = DateTime.utc(2020, 1, 1);
      final end = DateTime.utc(2026, 7, 30);
      expect(num_('DATEDIF(DATE(2020,1,1),DATE(2026,7,30),"D")'),
          end.difference(start).inDays.toDouble());

      // erro esperado: inicio depois do fim
      expect(numErr('DATEDIF(DATE(2026,1,1),DATE(2020,1,1),"Y")'), '#NUM!');
    });

    test('Novas Funcoes — IFS & SWITCH', () {
      expect(num_('IFS(A1>100,1,A1>5,2,TRUE,3)'), 2); // A1=10
      final wb = build();
      final c1 = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = 'SWITCH(2,1,"one",2,"two",3,"three","other")';
      expect((XSSFFormulaEvaluator(wb).evaluate(c1) as TextValue).value, 'two');
      final c2 = wb.getSheetAt(0).createRow(9).createCell(1)
        ..cellFormula = 'SWITCH(5,1,"one",2,"two","other")';
      expect((XSSFFormulaEvaluator(wb).evaluate(c2) as TextValue).value, 'other');

      // erro esperado: IFS sem nenhuma condicao verdadeira
      expect(numErr('IFS(FALSE,1)'), '#N/A');
    });

    test('HLOOKUP', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('Sheet1');
      s.createRow(0)
        ..createCell(0).setCellValue(1.0)
        ..createCell(1).setCellValue(2.0)
        ..createCell(2).setCellValue(3.0);
      s.createRow(1)
        ..createCell(0).setCellValue('um')
        ..createCell(1).setCellValue('dois')
        ..createCell(2).setCellValue('tres');
      final c = s.createRow(5).createCell(0)
        ..cellFormula = 'HLOOKUP(2,A1:C2,2,FALSE)';
      final v = XSSFFormulaEvaluator(wb).evaluate(c);
      expect((v as TextValue).value, 'dois');
    });

    test('ROW/COLUMN/ROWS/COLUMNS', () {
      expect(num_('ROW(B3)'), 3);
      expect(num_('COLUMN(B3)'), 2);
      expect(num_('ROWS(A1:A5)'), 5);
      expect(num_('COLUMNS(A1:C3)'), 3);
    });

    test('ISERR / IFNA', () {
      expect(num_('IF(ISERR(1/0),1,0)'), 1);
      expect(num_('IF(ISERR(NA()),1,0)'), 0); // #N/A nao conta como ISERR
      expect(num_('IFNA(5,-1)'), 5);
      final wb = build();
      final c = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = 'IFNA(NA(),"faltando")';
      expect((XSSFFormulaEvaluator(wb).evaluate(c) as TextValue).value, 'faltando');
    });

    test('PROPER & TEXT', () {
      final wb = build();
      final c1 = wb.getSheetAt(0).createRow(9).createCell(0)
        ..cellFormula = 'PROPER("hello world")';
      expect((XSSFFormulaEvaluator(wb).evaluate(c1) as TextValue).value, 'Hello World');

      final c2 = wb.getSheetAt(0).createRow(9).createCell(1)
        ..cellFormula = 'TEXT(1234.5,"#,##0.00")';
      expect((XSSFFormulaEvaluator(wb).evaluate(c2) as TextValue).value, '1,234.50');

      final c3 = wb.getSheetAt(0).createRow(9).createCell(2)
        ..cellFormula = 'TEXT(DATE(2026,7,30),"dd/mm/yyyy")';
      expect((XSSFFormulaEvaluator(wb).evaluate(c3) as TextValue).value, '30/07/2026');
    });
  });
}

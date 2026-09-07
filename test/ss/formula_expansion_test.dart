import 'package:test/test.dart';
import 'package:poe/poe.dart';

void main() {
  group('Financial Functions', () {
    test('PMT, FV, PV, NPER, NPV, IRR', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Fin');
      final evaluator = XSSFFormulaEvaluator(wb);

      // PMT: empréstimo de $10.000 a 8% a.a. por 10 anos (120 meses)
      // PMT(0.08/12, 120, 10000) ~= -121.33
      final pmt = evaluator.evaluateFormula('PMT(0.08/12, 120, 10000)');
      expect((pmt as NumVal).value, closeTo(-121.33, 0.01));

      // FV: $100 mensais por 10 anos a 5% a.a.
      // FV(0.05/12, 120, -100) ~= 15528.23
      final fv = evaluator.evaluateFormula('FV(0.05/12, 120, -100)');
      expect((fv as NumVal).value, closeTo(15528.23, 0.1));

      // PV: receber $500 mensais por 20 anos a 8% a.a.
      // PV(0.08/12, 240, 500) ~= -59777.15
      final pv = evaluator.evaluateFormula('PV(0.08/12, 240, 500)');
      expect((pv as NumVal).value, closeTo(-59777.15, 0.1));

      // NPER: pagar $100/mês para acumular $10.000 partindo de -$1.000 a 12% a.a.
      final nper = evaluator.evaluateFormula('NPER(0.12/12, -100, -1000, 10000)');
      expect((nper as NumVal).value, closeTo(60.08, 0.1));

      // NPV: taxa 10%, fluxos: 3000, 4200, 6800
      final npv = evaluator.evaluateFormula('NPV(0.1, 3000, 4200, 6800)');
      expect((npv as NumVal).value, closeTo(11307.29, 0.1));

      // IRR: investimento inicial -70.000 seguido de 12000, 15000, 18000, 21000, 26000
      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue(-70000.0);
      sheet.createRow(1).createCell(0).setCellValue(12000.0);
      sheet.createRow(2).createCell(0).setCellValue(15000.0);
      sheet.createRow(3).createCell(0).setCellValue(18000.0);
      sheet.createRow(4).createCell(0).setCellValue(21000.0);
      sheet.createRow(5).createCell(0).setCellValue(26000.0);

      final irr = evaluator.evaluateFormula('IRR(A1:A6)');
      expect((irr as NumVal).value, closeTo(0.0866, 0.001)); // ~8.66%
    });
  });

  group('Advanced Statistics Functions', () {
    test('STDEV.S, STDEV.P, VAR.S, VAR.P', () {
      final wb = XSSFWorkbook();
      final evaluator = XSSFFormulaEvaluator(wb);

      // Dados: 2, 4, 4, 4, 5, 5, 7, 9
      final stdevS = evaluator.evaluateFormula('STDEV.S(2, 4, 4, 4, 5, 5, 7, 9)');
      expect((stdevS as NumVal).value, closeTo(2.1381, 0.001));

      final stdevP = evaluator.evaluateFormula('STDEV.P(2, 4, 4, 4, 5, 5, 7, 9)');
      expect((stdevP as NumVal).value, closeTo(2.0, 0.001));

      final varS = evaluator.evaluateFormula('VAR.S(2, 4, 4, 4, 5, 5, 7, 9)');
      expect((varS as NumVal).value, closeTo(4.5714, 0.001));

      final varP = evaluator.evaluateFormula('VAR.P(2, 4, 4, 4, 5, 5, 7, 9)');
      expect((varP as NumVal).value, closeTo(4.0, 0.001));
    });

    test('PERCENTILE, RANK.EQ, RANK.AVG, CORREL, COVARIANCE, MODE, GEOMEAN, HARMEAN', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Stats');

      for (var i = 1; i <= 5; i++) {
        sheet.createRow(i - 1).createCell(0).setCellValue((i * 10).toDouble()); // 10, 20, 30, 40, 50
        sheet.getRow(i - 1)!.createCell(1).setCellValue((i * 2).toDouble()); // 2, 4, 6, 8, 10
      }

      final evaluator = XSSFFormulaEvaluator(wb);

      // PERCENTILE.INC(A1:A5, 0.5) -> 30
      final p50 = evaluator.evaluateFormula('PERCENTILE.INC(A1:A5, 0.5)');
      expect((p50 as NumVal).value, equals(30.0));

      // RANK.EQ(30, A1:A5) -> 3 (descendente)
      final rankVal = evaluator.evaluateFormula('RANK.EQ(30, A1:A5)');
      expect((rankVal as NumVal).value, equals(3.0));

      // CORREL(A1:A5, B1:B5) -> correlação perfeita 1.0
      final correl = evaluator.evaluateFormula('CORREL(A1:A5, B1:B5)');
      expect((correl as NumVal).value, closeTo(1.0, 0.001));

      // COVARIANCE.P(A1:A5, B1:B5) -> 40.0
      final cov = evaluator.evaluateFormula('COVARIANCE.P(A1:A5, B1:B5)');
      expect((cov as NumVal).value, closeTo(40.0, 0.001));

      // MODE.SNGL(1, 2, 2, 3) -> 2
      final mode = evaluator.evaluateFormula('MODE.SNGL(1, 2, 2, 3)');
      expect((mode as NumVal).value, equals(2.0));

      // GEOMEAN(4, 9) -> sqrt(36) = 6
      final geo = evaluator.evaluateFormula('GEOMEAN(4, 9)');
      expect((geo as NumVal).value, equals(6.0));

      // HARMEAN(2, 4) -> 2 / (1/2 + 1/4) = 2 / 0.75 = 2.666...
      final har = evaluator.evaluateFormula('HARMEAN(2, 4)');
      expect((har as NumVal).value, closeTo(2.6666, 0.001));
    });
  });

  group('Matrix and Subtotal Functions', () {
    test('SUBTOTAL, MMULT, TRANSPOSE, MDETERM', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Matrix');

      // A1:B2 = [[1, 2], [3, 4]]
      final r0 = sheet.createRow(0);
      r0.createCell(0).setCellValue(1.0);
      r0.createCell(1).setCellValue(2.0);

      final r1 = sheet.createRow(1);
      r1.createCell(0).setCellValue(3.0);
      r1.createCell(1).setCellValue(4.0);

      final evaluator = XSSFFormulaEvaluator(wb);

      // SUBTOTAL(9, A1:B2) -> SUM = 1 + 2 + 3 + 4 = 10
      final subSum = evaluator.evaluateFormula('SUBTOTAL(9, A1:B2)');
      expect((subSum as NumVal).value, equals(10.0));

      // SUBTOTAL(1, A1:B2) -> AVERAGE = 2.5
      final subAvg = evaluator.evaluateFormula('SUBTOTAL(1, A1:B2)');
      expect((subAvg as NumVal).value, equals(2.5));

      // MDETERM(A1:B2) -> 1*4 - 2*3 = -2
      final det = evaluator.evaluateFormula('MDETERM(A1:B2)');
      expect((det as NumVal).value, closeTo(-2.0, 0.001));

      // MMULT(A1:B2, A1:B2) -> [[7, 10], [15, 22]]
      final mm = evaluator.evaluateFormula('MMULT(A1:B2, A1:B2)');
      expect(mm, isA<RangeVal>());
      final mmRange = mm as RangeVal;
      expect((mmRange.rows[0][0] as NumVal).value, equals(7.0));
      expect((mmRange.rows[0][1] as NumVal).value, equals(10.0));
      expect((mmRange.rows[1][0] as NumVal).value, equals(15.0));
      expect((mmRange.rows[1][1] as NumVal).value, equals(22.0));

      // TRANSPOSE(A1:B2) -> [[1, 3], [2, 4]]
      final tr = evaluator.evaluateFormula('TRANSPOSE(A1:B2)');
      final trRange = tr as RangeVal;
      expect((trRange.rows[0][0] as NumVal).value, equals(1.0));
      expect((trRange.rows[0][1] as NumVal).value, equals(3.0));
      expect((trRange.rows[1][0] as NumVal).value, equals(2.0));
      expect((trRange.rows[1][1] as NumVal).value, equals(4.0));
    });
  });

  group('Modern Dynamic Array & Logical Functions', () {
    test('SEQUENCE, UNIQUE, SORT, FILTER, XMATCH, LET', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Modern');

      // Coluna A (Valores): 50, 20, 50, 10, 30
      final vals = [50.0, 20.0, 50.0, 10.0, 30.0];
      for (var i = 0; i < vals.length; i++) {
        sheet.createRow(i).createCell(0).setCellValue(vals[i]);
      }

      final evaluator = XSSFFormulaEvaluator(wb);

      // SEQUENCE(3, 2, 10, 5) -> [[10, 15], [20, 25], [30, 35]]
      final seq = evaluator.evaluateFormula('SEQUENCE(3, 2, 10, 5)');
      expect(seq, isA<RangeVal>());
      final seqRange = seq as RangeVal;
      expect(seqRange.rows.length, equals(3));
      expect(seqRange.rows[0].length, equals(2));
      expect((seqRange.rows[0][0] as NumVal).value, equals(10.0));
      expect((seqRange.rows[0][1] as NumVal).value, equals(15.0));
      expect((seqRange.rows[2][1] as NumVal).value, equals(35.0));

      // UNIQUE(A1:A5) -> [50, 20, 10, 30]
      final unq = evaluator.evaluateFormula('UNIQUE(A1:A5)');
      final unqRange = unq as RangeVal;
      expect(unqRange.rows.length, equals(4));

      // SORT(A1:A5) -> [10, 20, 30, 50, 50]
      final srt = evaluator.evaluateFormula('SORT(A1:A5)');
      final srtRange = srt as RangeVal;
      expect((srtRange.rows[0][0] as NumVal).value, equals(10.0));
      expect((srtRange.rows[4][0] as NumVal).value, equals(50.0));

      // XMATCH(30, A1:A5) -> 5
      final xmatch = evaluator.evaluateFormula('XMATCH(30, A1:A5)');
      expect((xmatch as NumVal).value, equals(5.0));

      // LET(x, 10, y, 25, x * y) -> 250
      final let1 = evaluator.evaluateFormula('LET(x, 10, y, 25, x * y)');
      expect((let1 as NumVal).value, equals(250.0));

      // LET(base, 5, altura, 8, (base * altura) / 2) -> 20
      final let2 = evaluator.evaluateFormula('LET(base, 5, altura, 8, (base * altura) / 2)');
      expect((let2 as NumVal).value, equals(20.0));
    });
  });
}

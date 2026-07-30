// Fase 8.5: DataFormatter — formatacao de exibicao de numeros e datas (en-US).
import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  const fmt = DataFormatter();
  String n(double v, String code) => fmt.formatRawCellContents(v, 200, code);

  group('numeros', () {
    test('General', () {
      expect(n(1234.0, 'General'), '1234');
      expect(n(1234.5, 'General'), '1234.5');
      expect(n(0.0, 'General'), '0');
    });

    test('decimais fixas', () {
      expect(n(1234.5, '0.00'), '1234.50');
      expect(n(1.005, '0.00'), '1.00'); // arredondamento binario tipico
      expect(n(3.14159, '0.000'), '3.142');
      expect(n(5.0, '0'), '5');
      expect(n(5.6, '0'), '6');
    });

    test('agrupamento de milhar', () {
      expect(n(1234567.0, '#,##0'), '1,234,567');
      expect(n(1234567.89, '#,##0.00'), '1,234,567.89');
      expect(n(12.0, '#,##0'), '12');
    });

    test('percentual', () {
      expect(n(0.1234, '0%'), '12%');
      expect(n(0.1234, '0.00%'), '12.34%');
    });

    test('negativos: secao dedicada com parenteses', () {
      // '_)' reserva um espaco (comportamento fiel ao POI).
      expect(n(-1234.0, '#,##0_);(#,##0)'), '(1,234)');
      expect(n(1234.0, '#,##0_);(#,##0)'), '1,234 ');
    });

    test('negativo em secao unica ganha sinal', () {
      expect(n(-12.5, '0.00'), '-12.50');
    });

    test('moeda com literal', () {
      expect(n(1234.5, '"R\$"#,##0.00'), 'R\$1,234.50');
      expect(n(1234.5, '\$#,##0.00'), '\$1,234.50');
    });
  });

  group('datas', () {
    // 2026-07-29 == serial 46232 (windowing 1900)
    final serial = DateUtil.getExcelDate(DateTime.utc(2026, 7, 29, 14, 5, 9));
    String d(String code) => fmt.formatRawCellContents(serial, 14, code);

    test('formatos de data comuns', () {
      expect(d('yyyy-mm-dd'), '2026-07-29');
      expect(d('m/d/yy'), '7/29/26');
      expect(d('d-mmm-yy'), '29-Jul-26');
      expect(d('mmmm'), 'July');
      expect(d('mmm-yy'), 'Jul-26');
    });

    test('horas e ambiguidade m=minuto', () {
      expect(d('h:mm'), '14:05');
      expect(d('h:mm:ss'), '14:05:09');
      expect(d('hh:mm:ss'), '14:05:09');
    });

    test('AM/PM usa 12 horas', () {
      expect(d('h:mm AM/PM'), '2:05 PM');
    });
  });

  group('formatCellValue via celula', () {
    test('numero com estilo de formato', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('S');
      final c = s.createRow(0).createCell(0)..setCellValue(1234.5);
      c.cellStyle = wb.createCellStyle()
        ..dataFormat = wb.createDataFormat('#,##0.00');
      expect(fmt.formatCellValue(c), '1,234.50');
    });

    test('texto e booleano', () {
      final wb = XSSFWorkbook();
      final s = wb.createSheet('S');
      final r = s.createRow(0);
      expect(fmt.formatCellValue(r.createCell(0)..setCellValue('abc')), 'abc');
      expect(fmt.formatCellValue(r.createCell(1)..setCellValue(true)), 'TRUE');
    });
  });
}

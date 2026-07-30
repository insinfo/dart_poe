// Testes do nucleo ss (Fase 8.1): CellReference, ranges, DateUtil (bug 1900),
// BuiltinFormats.
import 'package:poe/src/ss/ss.dart';
import 'package:test/test.dart';

void main() {
  group('CellReference: coluna <-> indice', () {
    test('convertNumToColString', () {
      expect(CellReference.convertNumToColString(0), 'A');
      expect(CellReference.convertNumToColString(3), 'D');
      expect(CellReference.convertNumToColString(25), 'Z');
      expect(CellReference.convertNumToColString(26), 'AA');
      expect(CellReference.convertNumToColString(27), 'AB');
      expect(CellReference.convertNumToColString(701), 'ZZ');
      expect(CellReference.convertNumToColString(702), 'AAA');
    });

    test('convertColStringToIndex', () {
      expect(CellReference.convertColStringToIndex('A'), 0);
      expect(CellReference.convertColStringToIndex('D'), 3);
      expect(CellReference.convertColStringToIndex('Z'), 25);
      expect(CellReference.convertColStringToIndex('AA'), 26);
      expect(CellReference.convertColStringToIndex('AAA'), 702);
      expect(CellReference.convertColStringToIndex(r'$C'), 2);
    });

    test('parse A1, absolutos e sheet', () {
      final b3 = CellReference('B3');
      expect(b3.row, 2);
      expect(b3.col, 1);
      expect(b3.isRowAbsolute, false);

      final abs = CellReference(r'$B$3');
      expect(abs.isRowAbsolute, true);
      expect(abs.isColAbsolute, true);
      expect(abs.formatAsString(), r'$B$3');

      final sheeted = CellReference("Sheet1!C10");
      expect(sheeted.sheetName, 'Sheet1');
      expect(sheeted.row, 9);
      expect(sheeted.col, 2);

      final spaced = CellReference("'My Sheet'!A1");
      expect(spaced.sheetName, 'My Sheet');
      expect(spaced.formatAsString(), "'My Sheet'!A1");
    });
  });

  group('CellRangeAddress', () {
    test('valueOf e formatAsString', () {
      final r = CellRangeAddress.valueOf('B2:D5');
      expect(r.firstRow, 1);
      expect(r.lastRow, 4);
      expect(r.firstCol, 1);
      expect(r.lastCol, 3);
      expect(r.numberOfCells, 12);
      expect(r.isInRange(3, 2), true);
      expect(r.isInRange(0, 0), false);
      expect(r.formatAsString(), 'B2:D5');
    });

    test('celula unica', () {
      final r = CellRangeAddress.valueOf('A1');
      expect(r.formatAsString(), 'A1');
      expect(r.numberOfCells, 1);
    });
  });

  group('DateUtil (fiel ao POI, bug 1900)', () {
    test('serial conhecido -> data', () {
      // 25569 = 1970-01-01 (epoch Unix) no windowing 1900.
      final d = DateUtil.getJavaDate(25569);
      expect(d, DateTime.utc(1970, 1, 1));
    });

    test('bug do dia falso 29/02/1900', () {
      // serial 60 == 29/02/1900 (inexistente) -> POI mapeia para 01/03/1900.
      final d = DateUtil.getJavaDate(60);
      expect(d, DateTime.utc(1900, 3, 1));
      // serial 59 == 28/02/1900.
      expect(DateUtil.getJavaDate(59), DateTime.utc(1900, 2, 28));
      // serial 61 == 01/03/1900.
      expect(DateUtil.getJavaDate(61), DateTime.utc(1900, 3, 1));
    });

    test('round-trip DateTime -> serial -> DateTime', () {
      final dt = DateTime.utc(2026, 7, 29, 13, 30, 0);
      final serial = DateUtil.getExcelDate(dt);
      final back = DateUtil.getJavaDate(serial);
      expect(back, dt);
    });

    test('getExcelDate valor conhecido', () {
      // 01/01/2000 == serial 36526 no windowing 1900.
      final serial = DateUtil.getExcelDate(DateTime.utc(2000, 1, 1));
      expect(serial, closeTo(36526, 1e-9));
    });
  });

  group('BuiltinFormats', () {
    test('indices conhecidos', () {
      expect(BuiltinFormats.getBuiltinFormat(0), 'General');
      expect(BuiltinFormats.getBuiltinFormat(2), '0.00');
      expect(BuiltinFormats.getBuiltinFormat(0x31), '@');
      expect(BuiltinFormats.getBuiltinFormat(0x17), isNull); // reservado
      expect(BuiltinFormats.getBuiltinFormatIndex('0.00'), 2);
      expect(BuiltinFormats.getBuiltinFormatIndex('nao-existe'), -1);
    });
  });

  group('enums de estilo (tokens OOXML)', () {
    test('parse/token', () {
      expect(HorizontalAlignment.parse('center'), HorizontalAlignment.center);
      expect(HorizontalAlignment.centerSelection.token, 'centerContinuous');
      expect(BorderStyle.double_.token, 'double');
      expect(FillPatternType.solidForeground.token, 'solid');
      expect(FontUnderline.parse('double'), FontUnderline.double_);
    });
  });
}

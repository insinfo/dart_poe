// Fase 9: records de celula BIFF (RK/MulRK/MulBlank/Label) + decodeRk.
// Fase 10: records de estilo BIFF (Font/XF/Format/Palette/Style).
import 'package:poe/src/hssf/record/cell_records.dart';
import 'package:poe/src/hssf/record/record.dart';
import 'package:poe/src/hssf/record/record_input_stream.dart';
import 'package:poe/src/hssf/record/style_records.dart';
import 'package:poe/src/ss/usermodel/border_style.dart';
import 'package:poe/src/ss/usermodel/fill_pattern_type.dart';
import 'package:poe/src/ss/usermodel/horizontal_alignment.dart';
import 'package:poe/src/ss/usermodel/vertical_alignment.dart';
import 'package:test/test.dart';

void main() {
  group('decodeRk (RKUtil)', () {
    test('inteiro (bit 0x02)', () {
      // rk = (valor << 2) | 0x02
      expect(decodeRk((100 << 2) | 0x02), 100);
      expect(decodeRk((-5 << 2) | 0x02), -5);
      expect(decodeRk((1234 << 2) | 0x02), 1234);
    });

    test('inteiro dividido por 100 (bit 0x01)', () {
      expect(decodeRk((100 << 2) | 0x03), 1.0); // 100/100
      expect(decodeRk((12345 << 2) | 0x03), closeTo(123.45, 1e-9));
    });

    test('double (sem bit 0x02) reconstroi IEEE754', () {
      // 1.5 = 0x3FF8000000000000 -> 30 bits altos = 0x3FF80000 (low 2 bits = 0)
      expect(decodeRk(0x3FF80000), 1.5);
      // 2.0 = 0x4000000000000000 -> 0x40000000
      expect(decodeRk(0x40000000), 2.0);
    });

    test('double dividido por 100', () {
      // 0x3FF80000 = 1.5, com bit 0x01 -> 0.015
      expect(decodeRk(0x3FF80000 | 0x01), closeTo(0.015, 1e-12));
    });
  });

  group('round-trip de records BIFF', () {
    R reparse<R>(Record r, R Function(RecordInputStream) parse) {
      final ris = RecordInputStream.fromBytes(r.serializeToBytes());
      ris.nextRecord();
      return parse(ris);
    }

    test('RKRecord', () {
      final rk = RKRecord(row: 3, column: 5, rkValue: (42 << 2) | 0x02, xfIndex: 15);
      final back = reparse(rk, RKRecord.parse);
      expect(back.row, 3);
      expect(back.column, 5);
      expect(back.value, 42);
    });

    test('LabelRecord (string inline latin1 e unicode)', () {
      final lbl = LabelRecord(row: 1, column: 2, value: 'Olá mundo', xfIndex: 7);
      final back = reparse(lbl, LabelRecord.parse);
      expect(back.row, 1);
      expect(back.column, 2);
      expect(back.value, 'Olá mundo');

      final lbl2 = LabelRecord(row: 0, column: 0, value: 'Ω≈ç', xfIndex: 0);
      final back2 = reparse(lbl2, LabelRecord.parse);
      expect(back2.value, 'Ω≈ç');
    });

    test('MulRKRecord (varias RK numa linha)', () {
      final mul = MulRKRecord(
        row: 4,
        firstColumn: 2,
        xfs: [15, 15, 15],
        rks: [(10 << 2) | 0x02, (20 << 2) | 0x02, (30 << 2) | 0x02],
      );
      final back = reparse(mul, MulRKRecord.parse);
      expect(back.row, 4);
      expect(back.firstColumn, 2);
      expect(back.lastColumn, 4);
      expect(back.numColumns, 3);
      expect([back.valueAt(0), back.valueAt(1), back.valueAt(2)], [10, 20, 30]);
    });

    test('MulBlankRecord', () {
      final mb = MulBlankRecord(row: 7, firstColumn: 1, xfs: [15, 15]);
      final back = reparse(mb, MulBlankRecord.parse);
      expect(back.row, 7);
      expect(back.firstColumn, 1);
      expect(back.lastColumn, 2);
      expect(back.numColumns, 2);
    });
  });

  group('round-trip de records de estilo BIFF (Fase 10)', () {
    R reparse<R>(Record r, R Function(RecordInputStream) parse) {
      final ris = RecordInputStream.fromBytes(r.serializeToBytes());
      ris.nextRecord();
      return parse(ris);
    }

    test('HSSFFontRecord (nome latin1, negrito, italico, sublinhado)', () {
      final f = HSSFFontRecord(
        height: 240,
        colorPaletteIndex: 0x0A,
        fontName: 'Calibri',
      )
        ..bold = true
        ..italic = true
        ..strikeout = true
        ..underline = 0x01;
      final back = reparse(f, HSSFFontRecord.parse);
      expect(back.sid, 0x0031);
      expect(back.height, 240);
      expect(back.colorPaletteIndex, 0x0A);
      expect(back.fontName, 'Calibri');
      expect(back.bold, isTrue);
      expect(back.italic, isTrue);
      expect(back.strikeout, isTrue);
      expect(back.underline, 0x01);
    });

    test('HSSFFontRecord (nome unicode)', () {
      final f = HSSFFontRecord(fontName: 'Ω≈ç Fonte');
      final back = reparse(f, HSSFFontRecord.parse);
      expect(back.fontName, 'Ω≈ç Fonte');
    });

    test('HSSFFontRecord (nome vazio ainda escreve byte de flags)', () {
      final f = HSSFFontRecord(fontName: '');
      final bytes = f.serializeToBytes();
      expect(bytes.length, 4 + 16); // cabecalho(4) + fixo(16), sem chars
      final back = reparse(f, HSSFFontRecord.parse);
      expect(back.fontName, '');
    });

    test('ExtendedFormatRecord (XF): alinhamento, bordas, preenchimento', () {
      final xf = ExtendedFormatRecord(fontIndex: 3, formatIndex: 9)
        ..alignment = HorizontalAlignment.center
        ..verticalAlignment = VerticalAlignment.center
        ..wrapText = true
        ..borderLeft = BorderStyle.thin
        ..borderRight = BorderStyle.medium
        ..borderTop = BorderStyle.dashed
        ..borderBottom = BorderStyle.slantedDashDot
        ..fillPattern = FillPatternType.solidForeground
        ..fillForegroundColor = 0x0A
        ..fillBackgroundColor = 0x09
        ..leftBorderColor = 0x08
        ..topBorderColor = 0x11
        ..parentIndex = 5;
      final back = reparse(xf, ExtendedFormatRecord.parse);
      expect(back.sid, 0x00E0);
      expect(back.dataSize, 20);
      expect(back.fontIndex, 3);
      expect(back.formatIndex, 9);
      expect(back.alignment, HorizontalAlignment.center);
      expect(back.verticalAlignment, VerticalAlignment.center);
      expect(back.wrapText, isTrue);
      expect(back.borderLeft, BorderStyle.thin);
      expect(back.borderRight, BorderStyle.medium);
      expect(back.borderTop, BorderStyle.dashed);
      expect(back.borderBottom, BorderStyle.slantedDashDot);
      expect(back.fillPattern, FillPatternType.solidForeground);
      expect(back.fillForegroundColor, 0x0A);
      expect(back.fillBackgroundColor, 0x09);
      expect(back.leftBorderColor, 0x08);
      expect(back.topBorderColor, 0x11);
      expect(back.parentIndex, 5);
    });

    test('ExtendedFormatRecord: bits nao usados pelos getters sao preservados no raw', () {
      final xf = ExtendedFormatRecord()
        ..locked = true
        ..hidden = true
        ..isStyleXf = true
        ..rotation = 45
        ..indent = 3
        ..shrinkToFit = true
        ..diagonalDirection = 2
        ..diagonalBorderColor = 7
        ..diagonalLineStyle = 5;
      final back = reparse(xf, ExtendedFormatRecord.parse);
      expect(back.locked, isTrue);
      expect(back.hidden, isTrue);
      expect(back.isStyleXf, isTrue);
      expect(back.rotation, 45);
      expect(back.indent, 3);
      expect(back.shrinkToFit, isTrue);
      expect(back.diagonalDirection, 2);
      expect(back.diagonalBorderColor, 7);
      expect(back.diagonalLineStyle, 5);
    });

    test('FormatRecord (indice + codigo de formato)', () {
      final fmt = FormatRecord(indexCode: 164, formatString: r'"R$"#,##0.00');
      final back = reparse(fmt, FormatRecord.parse);
      expect(back.sid, 0x041E);
      expect(back.indexCode, 164);
      expect(back.formatString, r'"R$"#,##0.00');
    });

    test('FormatRecord (string unicode)', () {
      final fmt = FormatRecord(indexCode: 165, formatString: '0.00 "Ω"');
      final back = reparse(fmt, FormatRecord.parse);
      expect(back.formatString, '0.00 "Ω"');
    });

    test('PaletteRecord (56 cores customizadas)', () {
      final colors = List.generate(56, (i) => PaletteColor(i, i * 2 % 256, i * 3 % 256));
      final pal = PaletteRecord(colors: colors);
      final back = reparse(pal, PaletteRecord.parse);
      expect(back.sid, 0x0092);
      expect(back.colors.length, 56);
      expect(back.colors[10].red, 10);
      expect(back.colors[10].green, 20);
      expect(back.colors[10].blue, 30);
      expect(back.colors[0].rgbInt, colors[0].rgbInt);
    });

    test('StyleRecord builtin', () {
      final st = StyleRecord.builtin(xfIndex: 20, builtinStyleId: 0, outlineStyleLevel: 1);
      final back = reparse(st, StyleRecord.parse);
      expect(back.sid, 0x0293);
      expect(back.isBuiltin, isTrue);
      expect(back.xfIndex, 20);
      expect(back.builtinStyleId, 0);
      expect(back.outlineStyleLevel, 1);
    });

    test('StyleRecord customizado (nome de usuario)', () {
      final st = StyleRecord.user(xfIndex: 42, name: 'MeuEstilo');
      final back = reparse(st, StyleRecord.parse);
      expect(back.isBuiltin, isFalse);
      expect(back.xfIndex, 42);
      expect(back.name, 'MeuEstilo');
    });
  });
}

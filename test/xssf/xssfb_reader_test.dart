import 'dart:typed_data';
import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('XSSFB (Excel Binary .xlsb)', () {
    test('XSSFBUtils: leitura e escrita de XLWideString e registros', () {
      final out = LittleEndianOutputBuffer();
      XSSFBUtils.writeXLWideString(out, 'Planilha de Teste');
      final data = out.toByteArray();

      final sb = StringBuffer();
      final bytesRead = XSSFBUtils.readXLWideString(data, 0, sb);
      expect(sb.toString(), equals('Planilha de Teste'));
      expect(bytesRead, equals(4 + 'Planilha de Teste'.length * 2));

      // Teste de gravação de registro com ID de 1 byte e 2 bytes
      final recOut = LittleEndianOutputBuffer();
      XSSFBUtils.writeRecord(recOut, 47, Uint8List.fromList([1, 2, 3])); // 1 byte ID
      XSSFBUtils.writeRecord(recOut, 156, Uint8List.fromList([10, 20])); // 2 bytes ID (156 >= 128)

      final recBytes = recOut.toByteArray();
      expect(recBytes[0], equals(47));
      expect(recBytes[1], equals(3)); // len 3
      expect(recBytes.sublist(2, 5), equals([1, 2, 3]));

      // 156: 156 & 0x7F = 28 | 0x80 = 156, 156 >> 7 = 1
      expect(recBytes[5], equals(156));
      expect(recBytes[6], equals(1));
      expect(recBytes[7], equals(2)); // len 2
      expect(recBytes.sublist(8, 10), equals([10, 20]));
    });

    test('XSSFBSharedStringsTable: parse de strings compartilhadas binárias', () {
      final out = LittleEndianOutputBuffer();
      // BrtBeginSst (159): count(4) + uniqueCount(4)
      final sstHdr = LittleEndianOutputBuffer()
        ..writeInt(2)
        ..writeInt(2);
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtBeginSst.id, sstHdr.toByteArray());

      // BrtSstItem (19): flags(1) + XLWideString
      for (final text in ['Produto A', 'Produto B']) {
        final itemOut = LittleEndianOutputBuffer()..writeByte(0);
        XSSFBUtils.writeXLWideString(itemOut, text);
        XSSFBUtils.writeRecord(out, XSSFBRecordType.brtSstItem.id, itemOut.toByteArray());
      }

      // BrtEndSst (160)
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtEndSst.id, Uint8List(0));

      final sst = XSSFBSharedStringsTable.fromBytes(out.toByteArray());
      expect(sst.count, equals(2));
      expect(sst.uniqueCount, equals(2));
      expect(sst.getItemAt(0), equals('Produto A'));
      expect(sst.getItemAt(1), equals('Produto B'));
      expect(sst.getItemAt(2), equals(''));
    });

    test('XSSFBSheetHandler: eventos de linha e células tipadas', () {
      final sst = XSSFBSharedStringsTable();
      sst.addString('Computador');

      final out = LittleEndianOutputBuffer();

      // Row 0
      final r0 = LittleEndianOutputBuffer()..writeInt(0); // rw = 0
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtRowHdr.id, r0.toByteArray());

      // Cell A1: SST String 'Computador' (col=0, style=0, sstIdx=0)
      final c0 = LittleEndianOutputBuffer()
        ..writeInt(0) // col
        ..writeByte(0)..writeByte(0)..writeByte(0) // style 24-bit
        ..writeByte(0) // flags
        ..writeInt(0); // sstIdx = 0
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtCellIsst.id, c0.toByteArray());

      // Cell B1: RK Number (col=1, style=0, rk=1500)
      // RK int: (1500 << 2) | 0x02 = 6002
      final c1 = LittleEndianOutputBuffer()
        ..writeInt(1) // col
        ..writeByte(0)..writeByte(0)..writeByte(0)
        ..writeByte(0)
        ..writeInt((1500 << 2) | 0x02);
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtCellRk.id, c1.toByteArray());

      // Cell C1: Real 64-bit double (3.14159)
      final c2 = LittleEndianOutputBuffer()
        ..writeInt(2) // col
        ..writeByte(0)..writeByte(0)..writeByte(0)
        ..writeByte(0)
        ..writeDouble(3.14159);
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtCellReal.id, c2.toByteArray());

      // Cell D1: Bool (true)
      final c3 = LittleEndianOutputBuffer()
        ..writeInt(3) // col
        ..writeByte(0)..writeByte(0)..writeByte(0)
        ..writeByte(0)
        ..writeByte(1);
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtCellBool.id, c3.toByteArray());

      // BrtEndSheetData
      XSSFBUtils.writeRecord(out, XSSFBRecordType.brtEndSheetData.id, Uint8List(0));

      final rowsStarted = <int>[];
      final rowsEnded = <int>[];
      final cells = <String, dynamic>{};

      final handler = _TestSheetContentsHandler(
        onStartRow: rowsStarted.add,
        onEndRow: rowsEnded.add,
        onCell: (ref, val, {formula, styleIndex}) => cells[ref] = val,
      );

      final sheetParser = XSSFBSheetHandler.fromBytes(
        out.toByteArray(),
        stringsTable: sst,
        handler: handler,
      );
      sheetParser.parse();

      expect(rowsStarted, equals([0]));
      expect(rowsEnded, equals([0]));
      expect(cells['A1'], equals('Computador'));
      expect(cells['B1'], equals(1500.0));
      expect(cells['C1'], closeTo(3.14159, 1e-5));
      expect(cells['D1'], equals(true));
    });

    test('XSSFBReader e WorkbookFactory: leitura completa de pacote .xlsb', () {
      // Criação de um pacote OPC .xlsb completo em memória
      final pkg = OPCPackage.create();

      // 1. Workbook.bin
      final wbOut = LittleEndianOutputBuffer();
      // BrtBundleSh para Sheet1 (rId1, 'Vendas')
      final sh1Out = LittleEndianOutputBuffer()
        ..writeInt(0) // hsState
        ..writeInt(1); // iTabID
      XSSFBUtils.writeXLWideString(sh1Out, 'rId1');
      XSSFBUtils.writeXLWideString(sh1Out, 'Vendas');
      XSSFBUtils.writeRecord(wbOut, XSSFBRecordType.brtBundleSh.id, sh1Out.toByteArray());

      final wbPart = pkg.createPart(
        '/xl/workbook.bin',
        'application/vnd.ms-excel.sheet.binary.macroEnabled.main',
      );
      wbPart.setBytes(wbOut.toByteArray());
      pkg.addRelationship(
        XSSFRelation.relOfficeDocument,
        '/xl/workbook.bin',
        id: 'rId1',
      );

      // Rel de workbook.bin -> sheet1.bin
      wbPart.addRelationship(
        XSSFRelation.relWorksheet,
        '/xl/worksheets/sheet1.bin',
        id: 'rId1',
      );

      // 2. SharedStrings.bin
      final sstOut = LittleEndianOutputBuffer();
      final sstHdr = LittleEndianOutputBuffer()..writeInt(1)..writeInt(1);
      XSSFBUtils.writeRecord(sstOut, XSSFBRecordType.brtBeginSst.id, sstHdr.toByteArray());
      final sstItem = LittleEndianOutputBuffer()..writeByte(0);
      XSSFBUtils.writeXLWideString(sstItem, 'Notebook Dell');
      XSSFBUtils.writeRecord(sstOut, XSSFBRecordType.brtSstItem.id, sstItem.toByteArray());
      XSSFBUtils.writeRecord(sstOut, XSSFBRecordType.brtEndSst.id, Uint8List(0));

      final sstPart = pkg.createPart(
        '/xl/sharedStrings.bin',
        'application/vnd.ms-excel.sharedStrings',
      );
      sstPart.setBytes(sstOut.toByteArray());

      // 3. Sheet1.bin
      final shOut = LittleEndianOutputBuffer();
      // Row 0: Header
      final r0 = LittleEndianOutputBuffer()..writeInt(0);
      XSSFBUtils.writeRecord(shOut, XSSFBRecordType.brtRowHdr.id, r0.toByteArray());
      // A1: SST String 'Notebook Dell'
      final a1 = LittleEndianOutputBuffer()
        ..writeInt(0)
        ..writeByte(0)..writeByte(0)..writeByte(0)
        ..writeByte(0)
        ..writeInt(0);
      XSSFBUtils.writeRecord(shOut, XSSFBRecordType.brtCellIsst.id, a1.toByteArray());
      // B1: Preço 4500 (RK)
      final b1 = LittleEndianOutputBuffer()
        ..writeInt(1)
        ..writeByte(0)..writeByte(0)..writeByte(0)
        ..writeByte(0)
        ..writeInt((4500 << 2) | 0x02);
      XSSFBUtils.writeRecord(shOut, XSSFBRecordType.brtCellRk.id, b1.toByteArray());
      XSSFBUtils.writeRecord(shOut, XSSFBRecordType.brtEndSheetData.id, Uint8List(0));

      final shPart = pkg.createPart(
        '/xl/worksheets/sheet1.bin',
        'application/vnd.ms-excel.worksheet',
      );
      shPart.setBytes(shOut.toByteArray());

      // Salva bytes do pacote .xlsb
      final xlsbBytes = pkg.saveToBytes();

      // Teste 1: Leitura via XSSFBReader
      final reader = XSSFBReader.fromBytes(xlsbBytes);
      expect(reader.sheets.length, equals(1));
      expect(reader.sheets.first.name, equals('Vendas'));
      expect(reader.sheets.first.partName, equals('/xl/worksheets/sheet1.bin'));

      final sstLoaded = reader.getSharedStringsTable();
      expect(sstLoaded, isNotNull);
      expect(sstLoaded!.getItemAt(0), equals('Notebook Dell'));

      // Teste 2: Conversão para XSSFWorkbook
      final wb = reader.toWorkbook();
      expect(wb.numberOfSheets, equals(1));
      final sheet = wb.getSheet('Vendas');
      expect(sheet, isNotNull);
      final row = sheet!.getRow(0);
      expect(row, isNotNull);
      expect(row!.getCell(0)?.stringCellValue, equals('Notebook Dell'));
      expect(row.getCell(1)?.numericCellValue, equals(4500.0));

      // Teste 3: Leitura transparente via WorkbookFactory
      final autoWb = WorkbookFactory.create(xlsbBytes);
      expect(autoWb, isNotNull);
      expect(autoWb.getSheet('Vendas')?.getRow(0)?.getCell(0)?.stringCellValue,
          equals('Notebook Dell'));
    });
  });
}

class _TestSheetContentsHandler implements XSSFBSheetContentsHandler {
  final void Function(int) onStartRow;
  final void Function(int) onEndRow;
  final void Function(String, dynamic, {String? formula, int? styleIndex}) onCell;

  _TestSheetContentsHandler({
    required this.onStartRow,
    required this.onEndRow,
    required this.onCell,
  });

  @override
  void startRow(int rowNum) => onStartRow(rowNum);

  @override
  void endRow(int rowNum) => onEndRow(rowNum);

  @override
  void cell(String cellRef, dynamic value, {int? styleIndex, String? formula}) =>
      onCell(cellRef, value, formula: formula, styleIndex: styleIndex);
}

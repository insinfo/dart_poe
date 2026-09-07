import 'dart:typed_data';
import 'package:test/test.dart';

import 'package:poe/src/hssf/record/cell_records.dart';
import 'package:poe/src/hssf/record/record_factory.dart';
import 'package:poe/src/hssf/record/record_input_stream.dart';
import 'package:poe/src/hssf/record/sheet_records.dart';
import 'package:poe/src/ss/util/cell_range_address.dart';

void main() {
  group('HSSF / BIFF8 Sheet & Cell Records Unit Tests', () {
    test('BoolErrRecord: round-trip booleano e erro', () {
      // Booleano TRUE
      final bTrue = BoolErrRecord.boolVal(row: 2, column: 3, value: true, xfIndex: 0x000F);
      expect(bTrue.booleanValue, isTrue);
      expect(bTrue.isError, isFalse);
      expect(bTrue.sid, BoolErrRecord.recordSid);
      expect(bTrue.dataSize, 8);
      final bTrueBytes = bTrue.serializeToBytes();

      final ris1 = RecordInputStream.fromBytes(bTrueBytes);
      expect(ris1.hasNextRecord(), isTrue);
      ris1.nextRecord();
      final parsed1 = RecordFactory.createRecord(ris1) as BoolErrRecord;
      expect(parsed1.row, 2);
      expect(parsed1.column, 3);
      expect(parsed1.booleanValue, isTrue);
      expect(parsed1.isError, isFalse);

      // Erro (#VALUE! = 0x0F)
      final bErr = BoolErrRecord.errorVal(row: 5, column: 1, errorCode: 0x0F, xfIndex: 0x0010);
      expect(bErr.isError, isTrue);
      expect(bErr.value, 0x0F);
      final bErrBytes = bErr.serializeToBytes();

      final ris2 = RecordInputStream.fromBytes(bErrBytes);
      ris2.nextRecord();
      final parsed2 = RecordFactory.createRecord(ris2) as BoolErrRecord;
      expect(parsed2.row, 5);
      expect(parsed2.column, 1);
      expect(parsed2.isError, isTrue);
      expect(parsed2.value, 0x0F);
    });

    test('StringRecord: round-trip de resultado textual de fórmula', () {
      final strRec = StringRecord('Resultado de Texto');
      expect(strRec.sid, StringRecord.recordSid);
      final bytes = strRec.serializeToBytes();

      final ris = RecordInputStream.fromBytes(bytes);
      ris.nextRecord();
      final parsed = RecordFactory.createRecord(ris) as StringRecord;
      expect(parsed.text, 'Resultado de Texto');
    });

    test('MergeCellsRecord: round-trip de regiões mescladas', () {
      final regions = [
        CellRangeAddress(1, 3, 0, 2), // A2:C4
        CellRangeAddress(5, 5, 1, 4), // B6:E6
      ];
      final mergeRec = MergeCellsRecord(regions);
      expect(mergeRec.sid, MergeCellsRecord.recordSid);
      expect(mergeRec.dataSize, 2 + 8 * 2);
      final bytes = mergeRec.serializeToBytes();

      final ris = RecordInputStream.fromBytes(bytes);
      ris.nextRecord();
      final parsed = RecordFactory.createRecord(ris) as MergeCellsRecord;
      expect(parsed.regions.length, 2);
      expect(parsed.regions[0].firstRow, 1);
      expect(parsed.regions[0].lastRow, 3);
      expect(parsed.regions[0].firstCol, 0);
      expect(parsed.regions[0].lastCol, 2);
      expect(parsed.regions[1].formatAsString(), 'B6:E6');
    });

    test('ColumnInfoRecord e DefaultColWidthRecord: round-trip', () {
      final defCol = DefaultColWidthRecord(12);
      expect(defCol.sid, DefaultColWidthRecord.recordSid);
      expect(defCol.dataSize, 2);
      final defBytes = defCol.serializeToBytes();

      final ris1 = RecordInputStream.fromBytes(defBytes);
      ris1.nextRecord();
      final parsedDef = RecordFactory.createRecord(ris1) as DefaultColWidthRecord;
      expect(parsedDef.width, 12);

      final colInfo = ColumnInfoRecord(
        firstCol: 1,
        lastCol: 3,
        colWidth: 256 * 15,
        xfIndex: 0x000F,
      );
      colInfo.hidden = true;
      expect(colInfo.hidden, isTrue);
      expect(colInfo.sid, ColumnInfoRecord.recordSid);
      expect(colInfo.dataSize, 12);
      final colBytes = colInfo.serializeToBytes();

      final ris2 = RecordInputStream.fromBytes(colBytes);
      ris2.nextRecord();
      final parsedCol = RecordFactory.createRecord(ris2) as ColumnInfoRecord;
      expect(parsedCol.firstCol, 1);
      expect(parsedCol.lastCol, 3);
      expect(parsedCol.colWidth, 256 * 15);
      expect(parsedCol.hidden, isTrue);
    });

    test('WindowTwoRecord e PaneRecord: round-trip', () {
      final win2 = WindowTwoRecord();
      win2.displayGridlines = false;
      win2.freezePanes = true;
      expect(win2.displayGridlines, isFalse);
      expect(win2.freezePanes, isTrue);
      expect(win2.sid, WindowTwoRecord.recordSid);
      expect(win2.dataSize, 18);
      final win2Bytes = win2.serializeToBytes();

      final ris1 = RecordInputStream.fromBytes(win2Bytes);
      ris1.nextRecord();
      final parsedWin2 = RecordFactory.createRecord(ris1) as WindowTwoRecord;
      expect(parsedWin2.displayGridlines, isFalse);
      expect(parsedWin2.freezePanes, isTrue);

      final pane = PaneRecord(x: 2, y: 3, topRow: 3, leftColumn: 2);
      expect(pane.sid, PaneRecord.recordSid);
      expect(pane.dataSize, 10);
      final paneBytes = pane.serializeToBytes();

      final ris2 = RecordInputStream.fromBytes(paneBytes);
      ris2.nextRecord();
      final parsedPane = RecordFactory.createRecord(ris2) as PaneRecord;
      expect(parsedPane.x, 2);
      expect(parsedPane.y, 3);
      expect(parsedPane.topRow, 3);
      expect(parsedPane.leftColumn, 2);
    });

    test('RecordInputStream: concatenação transparente de ContinueRecord (0x003C)', () {
      // Cria um registro principal (sid 0x0123) com 6 bytes e um ContinueRecord (0x003C) com 4 bytes
      final streamBuilder = BytesBuilder();
      
      // Registro 1: sid 0x0123, size 6, data: [1, 2, 3, 4, 5, 6]
      streamBuilder.add(Uint8List.fromList([
        0x23, 0x01, // sid
        0x06, 0x00, // length
        1, 2, 3, 4, 5, 6,
      ]));
      
      // ContinueRecord: sid 0x003C, size 4, data: [7, 8, 9, 10]
      streamBuilder.add(Uint8List.fromList([
        0x3C, 0x00, // sid ContinueRecord
        0x04, 0x00, // length
        7, 8, 9, 10,
      ]));

      final ris = RecordInputStream.fromBytes(streamBuilder.toBytes());
      expect(ris.hasNextRecord(), isTrue);
      ris.nextRecord();
      expect(ris.sid, 0x0123);

      // Ler os 10 bytes continuamente عبر readFully
      final allBytes = Uint8List(10);
      ris.readFully(allBytes);
      expect(allBytes, [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);
    });
  });
}

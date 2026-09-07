import 'dart:convert';
import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:poe/src/ddf/escher_record.dart';
import 'package:poe/src/ddf/escher_record_types.dart';

void main() {
  group('Escher Drawing Format (DDF)', () {
    test('Parse and round-trip EscherDgRecord and EscherDggRecord', () {
      final dgg = EscherDggRecord(
        options: 0,
        recordId: EscherRecordTypes.dgg,
        recordSize: 16,
        maxShapeId: 1024,
        numClusters: 2,
        numShapesSaved: 10,
        drawingsSaved: 1,
      );
      final bytes = dgg.toBytes();
      expect(bytes.length, equals(8 + 16));

      final res = EscherRecord.readFrom(bytes, 0);
      expect(res.record, isA<EscherDggRecord>());
      final parsedDgg = res.record as EscherDggRecord;
      expect(parsedDgg.maxShapeId, equals(1024));
      expect(parsedDgg.numShapesSaved, equals(10));
    });

    test('Parse and round-trip EscherSpRecord and EscherClientAnchorRecord', () {
      final sp = EscherSpRecord(
        options: (1 << 4) | 0x02, // instance=1, ver=2
        recordId: EscherRecordTypes.sp,
        recordSize: 8,
        shapeId: 1025,
        flags: 0xA00,
      );

      final anchor = EscherClientAnchorRecord(
        options: 0,
        recordId: EscherRecordTypes.clientAnchor,
        recordSize: 18,
        flag: 0,
        col1: 1,
        dx1: 10,
        row1: 2,
        dy1: 20,
        col2: 5,
        dx2: 50,
        row2: 10,
        dy2: 100,
      );

      final spBytes = sp.toBytes();
      final spRes = EscherRecord.readFrom(spBytes, 0);
      expect(spRes.record, isA<EscherSpRecord>());
      final parsedSp = spRes.record as EscherSpRecord;
      expect(parsedSp.shapeId, equals(1025));

      final anchorBytes = anchor.toBytes();
      final anchorRes = EscherRecord.readFrom(anchorBytes, 0);
      expect(anchorRes.record, isA<EscherClientAnchorRecord>());
      final parsedAnchor = anchorRes.record as EscherClientAnchorRecord;
      expect(parsedAnchor.col1, equals(1));
      expect(parsedAnchor.row2, equals(10));
    });

    test('Parse container record tree (DgContainer -> SpContainer -> Sp, Opt, Anchor)', () {
      final sp = EscherSpRecord(
        options: 0x0002,
        recordId: EscherRecordTypes.sp,
        recordSize: 8,
        shapeId: 1025,
        flags: 0,
      );

      final textbox = EscherTextboxRecord(
        options: 0,
        recordId: EscherRecordTypes.textbox,
        recordSize: 11,
        data: Uint8List.fromList(ascii.encode('Hello World')),
      );

      final spContainer = EscherContainerRecord.create(
        EscherRecordTypes.spContainer,
        [sp, textbox],
      );

      final dgContainer = EscherContainerRecord.create(
        EscherRecordTypes.dgContainer,
        [spContainer],
      );

      final treeBytes = dgContainer.toBytes();
      final res = EscherRecord.readFrom(treeBytes, 0);

      expect(res.record, isA<EscherContainerRecord>());
      final parsedDg = res.record as EscherContainerRecord;
      expect(parsedDg.recordId, equals(EscherRecordTypes.dgContainer));
      expect(parsedDg.childRecords.length, equals(1));

      final childSpContainer = parsedDg.childRecords.first as EscherContainerRecord;
      expect(childSpContainer.recordId, equals(EscherRecordTypes.spContainer));
      expect(childSpContainer.childRecords.length, equals(2));

      final parsedTextbox = childSpContainer.getChild<EscherTextboxRecord>();
      expect(parsedTextbox, isNotNull);
      expect(ascii.decode(parsedTextbox!.data), equals('Hello World'));
    });
  });
}

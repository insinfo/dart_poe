import 'dart:convert';
import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:poe/src/hwmf/hwmf_picture.dart';
import 'package:poe/src/hemf/hemf_picture.dart';

void main() {
  group('Windows Metafiles (WMF & EMF)', () {
    test('HwmfPicture parse placeable header, records, and extract text', () {
      final builder = BytesBuilder();

      // Placeable header (22 bytes)
      final ph = ByteData(22);
      ph.setUint32(0, HwmfPlaceableHeader.magic, Endian.little);
      ph.setUint16(4, 0, Endian.little);
      ph.setInt16(6, 0, Endian.little); // x1
      ph.setInt16(8, 0, Endian.little); // y1
      ph.setInt16(10, 800, Endian.little); // x2
      ph.setInt16(12, 600, Endian.little); // y2
      ph.setUint16(14, 1440, Endian.little); // inch
      builder.add(ph.buffer.asUint8List());

      // Standard WMF header (18 bytes)
      final wh = ByteData(18);
      wh.setUint16(0, 1, Endian.little); // memory
      wh.setUint16(2, 9, Endian.little); // header size
      wh.setUint16(4, 0x0300, Endian.little); // version 3.0
      wh.setUint32(6, 100, Endian.little); // file size in words
      wh.setUint16(10, 1, Endian.little); // num objects
      wh.setUint32(12, 10, Endian.little); // max record
      builder.add(wh.buffer.asUint8List());

      // Record 1: SetWindowExt (size=5 words = 10 bytes, func=0x020C)
      final r1 = ByteData(10);
      r1.setUint32(0, 5, Endian.little);
      r1.setUint16(4, HwmfRecordType.setWindowExt, Endian.little);
      r1.setInt16(6, 600, Endian.little); // y
      r1.setInt16(8, 800, Endian.little); // x
      builder.add(r1.buffer.asUint8List());

      // Record 2: TextOut (size = 3 words + (len+1)/2 words, func=0x0521)
      final text = 'Antigravity PoE';
      final textBytes = latin1.encode(text);
      final textWords = 3 + ((textBytes.length + 2 + 1) ~/ 2);
      final r2 = ByteData(textWords * 2);
      r2.setUint32(0, textWords, Endian.little);
      r2.setUint16(4, HwmfRecordType.textOut, Endian.little);
      r2.setInt16(6, textBytes.length, Endian.little);
      for (var i = 0; i < textBytes.length; i++) {
        r2.setUint8(8 + i, textBytes[i]);
      }
      builder.add(r2.buffer.asUint8List());

      // Record 3: EOF (size=3 words, func=0x0000)
      final r3 = ByteData(6);
      r3.setUint32(0, 3, Endian.little);
      r3.setUint16(4, HwmfRecordType.eof, Endian.little);
      builder.add(r3.buffer.asUint8List());

      final pic = HwmfPicture.fromBytes(builder.toBytes());
      expect(pic.placeableHeader, isNotNull);
      expect(pic.placeableHeader!.width, equals(800));
      expect(pic.placeableHeader!.height, equals(600));
      expect(pic.header.version, equals(0x0300));
      expect(pic.records.length, equals(3));
      expect(pic.extractText(), contains('Antigravity PoE'));
    });

    test('HemfPicture parse EMF header and records', () {
      final builder = BytesBuilder();

      // EMR_HEADER record (88 bytes)
      final recHdr = ByteData(88);
      recHdr.setUint32(0, HemfRecordType.header, Endian.little); // type
      recHdr.setUint32(4, 88, Endian.little); // size

      // Bounds
      recHdr.setInt32(8, 0, Endian.little);
      recHdr.setInt32(12, 0, Endian.little);
      recHdr.setInt32(16, 1024, Endian.little);
      recHdr.setInt32(20, 768, Endian.little);

      // Frame
      recHdr.setInt32(24, 0, Endian.little);
      recHdr.setInt32(28, 0, Endian.little);
      recHdr.setInt32(32, 20000, Endian.little);
      recHdr.setInt32(36, 15000, Endian.little);

      // Signature 0x28434D45
      recHdr.setUint32(40, HemfHeader.signatureMagic, Endian.little);
      recHdr.setUint32(44, 0x00010000, Endian.little); // version 1.0
      recHdr.setUint32(48, 120, Endian.little); // bytes
      recHdr.setUint32(52, 3, Endian.little); // records
      recHdr.setUint16(56, 1, Endian.little); // handles

      builder.add(recHdr.buffer.asUint8List());

      // Record 2: Rectangle (size=24)
      final r2 = ByteData(24);
      r2.setUint32(0, HemfRecordType.rectangle, Endian.little);
      r2.setUint32(4, 24, Endian.little);
      r2.setInt32(8, 10, Endian.little);
      r2.setInt32(12, 10, Endian.little);
      r2.setInt32(16, 100, Endian.little);
      r2.setInt32(20, 100, Endian.little);
      builder.add(r2.buffer.asUint8List());

      // Record 3: EOF (size=20)
      final r3 = ByteData(20);
      r3.setUint32(0, HemfRecordType.eof, Endian.little);
      r3.setUint32(4, 20, Endian.little);
      builder.add(r3.buffer.asUint8List());

      final emf = HemfPicture.fromBytes(builder.toBytes());
      expect(emf.header.signature, equals(HemfHeader.signatureMagic));
      expect(emf.header.boundsWidth, equals(1024));
      expect(emf.header.boundsHeight, equals(768));
      expect(emf.records.length, equals(2));
      expect(emf.records.first.recordType, equals(HemfRecordType.rectangle));
    });

    test('HemfPicture throws on invalid signature', () {
      final badData = ByteData(88);
      badData.setUint32(0, HemfRecordType.header, Endian.little);
      badData.setUint32(4, 88, Endian.little);
      badData.setUint32(40, 0x12345678, Endian.little); // wrong signature

      expect(() => HemfPicture.fromBytes(badData.buffer.asUint8List()), throwsFormatException);
    });
  });
}

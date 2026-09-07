import 'dart:convert';
import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:poe/src/hmef/compressed_rtf.dart';
import 'package:poe/src/hmef/hmef_message.dart';
import 'package:poe/src/hmef/tnef_property.dart';

void main() {
  group('HMEF (winmail.dat / TNEF)', () {
    test('CompressedRTF uncompressed roundtrip (MELA)', () {
      final rtfContent = ascii.encode(r'{\rtf1\ansi Test RTF content}');
      final header = ByteData(16);
      header.setUint32(0, rtfContent.length + 12, Endian.little); // compressedSize
      header.setUint32(4, rtfContent.length, Endian.little); // decompressedSize
      header.setUint32(8, CompressedRTF.uncompressedSignature, Endian.little); // MELA
      header.setUint32(12, 0, Endian.little); // CRC

      final stream = Uint8List.fromList([...header.buffer.asUint8List(), ...rtfContent]);
      final decompressed = CompressedRTF().decompressToString(stream);
      expect(decompressed, equals(r'{\rtf1\ansi Test RTF content}'));
    });

    test('CompressedRTF compressed LZFu decompression with preload dictionary reference', () {
      // In LZFu:
      // Dict preload contains: "{\rtf1\ansi\mac\deff0\deftab720{\fonttbl;}{\f0\fnil \froman \fswiss "
      // First 6 bytes of dict are "{\rtf1" at position 0!
      // Let's create a compressed stream:
      // flagByte: bit 0 = 1 (compressed), bits 1..7 = 0
      // 2 bytes reference: refPos=0, length=6 (len byte = 6 - 2 = 4).
      // Since refPos = 0: pt1 = 0, pt2 = (0 << 4) | 4 = 0x04.
      final header = ByteData(16);
      header.setUint32(0, 3 + 12, Endian.little);
      header.setUint32(4, 6, Endian.little); // decompressed size: 6 bytes
      header.setUint32(8, CompressedRTF.compressedSignature, Endian.little); // LZFu
      header.setUint32(12, 0, Endian.little);

      final payload = [
        0x01, // flag byte: bit 0 is compressed (1)
        0x00, // pt1 (high 8 bits of refPos = 0)
        0x04, // pt2 (low 4 bits of refPos = 0, length - 2 = 4 -> length = 6)
      ];

      final stream = Uint8List.fromList([...header.buffer.asUint8List(), ...payload]);
      final decompressed = CompressedRTF().decompressToString(stream);
      expect(decompressed, equals(r'{\rtf1'));
    });

    test('HMEFMessage parse valid TNEF stream with subject, body and attachment', () {
      final builder = BytesBuilder();
      // Signature 0x223E9F78
      final sig = ByteData(6);
      sig.setUint32(0, HMEFMessage.headerSignature, Endian.little);
      sig.setUint16(4, 0x1234, Endian.little); // fileId
      builder.add(sig.buffer.asUint8List());

      // Helper to add an attribute
      void addAttr(int level, int id, int type, List<int> data) {
        builder.addByte(level);
        final hdr = ByteData(8);
        hdr.setUint16(0, id, Endian.little);
        hdr.setUint16(2, type, Endian.little);
        hdr.setUint32(4, data.length, Endian.little);
        builder.add(hdr.buffer.asUint8List());
        builder.add(data);
        // Checksum
        var sum = 0;
        for (final b in data) {
          sum = (sum + b) & 0xFFFF;
        }
        final cs = ByteData(2);
        cs.setUint16(0, sum, Endian.little);
        builder.add(cs.buffer.asUint8List());
      }

      // Subject
      final subjectBytes = latin1.encode('Relatorio de Vendas Q3\x00');
      addAttr(TNEFProperty.levelMessage, TNEFProperty.idSubject.id, TNEFProperty.typeString, subjectBytes);

      // Body
      final bodyBytes = latin1.encode('Segue em anexo o arquivo solicitado.\x00');
      addAttr(TNEFProperty.levelMessage, TNEFProperty.idBody.id, TNEFProperty.typeText, bodyBytes);

      // Attachment 1: RenderData
      addAttr(TNEFProperty.levelAttachment, TNEFProperty.idAttachRenderData.id, TNEFProperty.typeByte, [0x01, 0x02]);

      // Attachment 1: Title
      final titleBytes = latin1.encode('planilha.xlsx\x00');
      addAttr(TNEFProperty.levelAttachment, TNEFProperty.idAttachTitle.id, TNEFProperty.typeString, titleBytes);

      // Attachment 1: Data
      final fileData = [0x50, 0x4B, 0x03, 0x04, 0x00, 0x01];
      addAttr(TNEFProperty.levelAttachment, TNEFProperty.idAttachData.id, TNEFProperty.typeByte, fileData);

      // EOF marker
      builder.addByte(0x00);

      final msgBytes = builder.toBytes();
      final msg = HMEFMessage.fromBytes(msgBytes);

      expect(msg.subject, equals('Relatorio de Vendas Q3'));
      expect(msg.bodyText, equals('Segue em anexo o arquivo solicitado.'));
      expect(msg.attachments.length, equals(1));

      final att = msg.attachments.first;
      expect(att.filename, equals('planilha.xlsx'));
      expect(att.contents, equals(Uint8List.fromList(fileData)));
    });

    test('HMEFMessage throws on invalid signature', () {
      final invalidBytes = Uint8List.fromList([0x00, 0x00, 0x00, 0x00, 0x00, 0x00]);
      expect(() => HMEFMessage.fromBytes(invalidBytes), throwsFormatException);
    });
  });
}

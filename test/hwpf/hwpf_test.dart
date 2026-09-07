// Tests for HWPF (Word .doc) binary document reader
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

/// Build a minimal synthetic .doc OLE2 file with a WordDocument stream
/// and a 0Table stream containing a CLX piece table.
Uint8List _buildSyntheticDoc(String text, {bool unicode = false}) {
  // Build WordDocument stream
  // FIB header at offset 0, text at offset 0x0200
  final textBytes = <int>[];

  if (unicode) {
    for (final ch in text.codeUnits) {
      textBytes.add(ch & 0xFF);
      textBytes.add((ch >> 8) & 0xFF);
    }
  } else {
    for (final ch in text.codeUnits) {
      textBytes.add(ch & 0xFF);
    }
  }

  // Calculate total WordDocument size = 0x0200 (header) + text bytes
  final wordDocSize = 0x0200 + textBytes.length;
  final wordDocData = Uint8List(wordDocSize);

  // FIB header
  // wIdent = 0xA5EC (Word magic)
  wordDocData[0x00] = 0xEC;
  wordDocData[0x01] = 0xA5;
  // nFib
  wordDocData[0x02] = 0xC1;
  wordDocData[0x03] = 0x00;
  // lid = 0x0409 (English US)
  wordDocData[0x06] = 0x09;
  wordDocData[0x07] = 0x04;
  // flags — bit 9 set = use 1Table; we'll use 0Table (bit 9 = 0)
  wordDocData[0x0A] = 0x00;
  wordDocData[0x0B] = 0x00;

  // ccpText at 0x4C (char count of main doc body)
  final ccpText = text.length;
  wordDocData[0x4C] = ccpText & 0xFF;
  wordDocData[0x4D] = (ccpText >> 8) & 0xFF;
  wordDocData[0x4E] = (ccpText >> 16) & 0xFF;
  wordDocData[0x4F] = (ccpText >> 24) & 0xFF;

  // Text content at 0x0200
  for (var i = 0; i < textBytes.length; i++) {
    wordDocData[0x0200 + i] = textBytes[i];
  }

  // Build 0Table stream with CLX piece table
  // CLX = Prc* Pcdt
  // Pcdt: byte 0x02 + int32 lcb + PLC(n+1 CPs + n PDs)
  // For 1 piece: lcb = 2*4 + 1*8 = 16, total = 1 + 4 + 16 = 21

  final n = 1; // one piece
  final lcbPcdt = (n + 1) * 4 + n * 8; // 16
  final tableSize = 1 + 4 + lcbPcdt; // 21

  // We need to know fcClx offset in the table stream
  // Let's put CLX at the start of the table stream
  final fcClx = 0;
  final lcbClx = tableSize;

  // Set fcClx and lcbClx in FIB at offsets 0x01A2 and 0x01A6
  if (wordDocData.length >= 0x01AA) {
    wordDocData[0x01A2] = fcClx & 0xFF;
    wordDocData[0x01A3] = (fcClx >> 8) & 0xFF;
    wordDocData[0x01A4] = (fcClx >> 16) & 0xFF;
    wordDocData[0x01A5] = (fcClx >> 24) & 0xFF;

    wordDocData[0x01A6] = lcbClx & 0xFF;
    wordDocData[0x01A7] = (lcbClx >> 8) & 0xFF;
    wordDocData[0x01A8] = (lcbClx >> 16) & 0xFF;
    wordDocData[0x01A9] = (lcbClx >> 24) & 0xFF;
  }

  final tableData = Uint8List(tableSize);
  var offset = 0;

  // Pcdt marker
  tableData[offset++] = 0x02;

  // lcb
  tableData[offset++] = lcbPcdt & 0xFF;
  tableData[offset++] = (lcbPcdt >> 8) & 0xFF;
  tableData[offset++] = (lcbPcdt >> 16) & 0xFF;
  tableData[offset++] = (lcbPcdt >> 24) & 0xFF;

  // CP[0] = 0
  tableData[offset++] = 0;
  tableData[offset++] = 0;
  tableData[offset++] = 0;
  tableData[offset++] = 0;

  // CP[1] = ccpText
  tableData[offset++] = ccpText & 0xFF;
  tableData[offset++] = (ccpText >> 8) & 0xFF;
  tableData[offset++] = (ccpText >> 16) & 0xFF;
  tableData[offset++] = (ccpText >> 24) & 0xFF;

  // PD[0]: wFlags(2 bytes) + fc(4 bytes) + prm(2 bytes)
  // wFlags = 0
  tableData[offset++] = 0;
  tableData[offset++] = 0;

  // fc: For ANSI text, set bit 30 (0x40000000) and fc = byteOffset * 2
  // For Unicode, fc = byteOffset (no bit 30)
  final byteOffset = 0x0200;
  if (unicode) {
    // Unicode: fc = byteOffset
    tableData[offset++] = byteOffset & 0xFF;
    tableData[offset++] = (byteOffset >> 8) & 0xFF;
    tableData[offset++] = (byteOffset >> 16) & 0xFF;
    tableData[offset++] = (byteOffset >> 24) & 0xFF;
  } else {
    // ANSI: fc = (byteOffset * 2) | 0x40000000
    final fc = (byteOffset * 2) | 0x40000000;
    tableData[offset++] = fc & 0xFF;
    tableData[offset++] = (fc >> 8) & 0xFF;
    tableData[offset++] = (fc >> 16) & 0xFF;
    tableData[offset++] = (fc >> 24) & 0xFF;
  }

  // prm = 0
  tableData[offset++] = 0;
  tableData[offset++] = 0;

  // Create OLE2 package
  return POIFSFileSystem.createPackage({
    'WordDocument': Uint8List.fromList(wordDocData),
    '0Table': tableData,
  });
}

void main() {
  group('HWPFDocument (Word .doc)', () {
    test('leitura de texto ANSI simples', () {
      final text = 'Hello World from Word document.';
      final docBytes = _buildSyntheticDoc(text);

      expect(FileMagic.valueOf(docBytes), equals(FileMagic.ole2));

      final doc = HWPFDocument.fromBytes(docBytes);
      expect(doc.fib.isValid, isTrue);
      expect(doc.text, equals(text));
    });

    test('parágrafos separados por \\r', () {
      final text = 'Parágrafo 1\rParágrafo 2\rParágrafo 3';
      final docBytes = _buildSyntheticDoc(text);

      final doc = HWPFDocument.fromBytes(docBytes);
      expect(doc.paragraphCount, equals(3));
      expect(doc.paragraphs[0].text, equals('Parágrafo 1'));
      expect(doc.paragraphs[1].text, equals('Parágrafo 2'));
      expect(doc.paragraphs[2].text, equals('Parágrafo 3'));
    });

    test('FIB detecta magic number inválido', () {
      // Create a broken doc with wrong magic
      final streams = <String, Uint8List>{
        'WordDocument': Uint8List(512), // all zeros = invalid magic
        '0Table': Uint8List(4),
      };
      final badBytes = POIFSFileSystem.createPackage(streams);

      expect(
        () => HWPFDocument.fromBytes(badBytes),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

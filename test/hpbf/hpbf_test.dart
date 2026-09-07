// Tests for HPBF (Publisher .pub) binary document reader
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('HPBFDocument (Publisher .pub)', () {
    test('leitura de texto ANSI de stream Contents', () {
      // Build a simple Publisher-like OLE2 with a Contents stream
      final text = 'Hello Publisher Document!';
      final textBytes = Uint8List.fromList(text.codeUnits);

      final pubBytes = POIFSFileSystem.createPackage({
        'Contents': textBytes,
      });

      expect(FileMagic.valueOf(pubBytes), equals(FileMagic.ole2));

      final doc = HPBFDocument.fromBytes(pubBytes);
      expect(doc.text, contains('Hello Publisher Document'));
    });

    test('leitura de texto UTF-16LE de stream Contents', () {
      // Build UTF-16LE text
      final text = 'Publicação em Português';
      final bb = BytesBuilder(copy: false);
      for (final ch in text.codeUnits) {
        bb.addByte(ch & 0xFF);
        bb.addByte((ch >> 8) & 0xFF);
      }

      final pubBytes = POIFSFileSystem.createPackage({
        'Contents': bb.toBytes(),
      });

      final doc = HPBFDocument.fromBytes(pubBytes);
      expect(doc.text, contains('Publica'));
    });

    test('documento vazio retorna texto vazio sem erro', () {
      final pubBytes = POIFSFileSystem.createPackage({
        'SomeStream': Uint8List(0),
      });

      final doc = HPBFDocument.fromBytes(pubBytes);
      expect(doc.text, isEmpty);
      expect(doc.textSections, isEmpty);
    });
  });
}

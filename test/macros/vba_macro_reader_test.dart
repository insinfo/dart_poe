import 'dart:convert';
import 'dart:typed_data';
import 'package:test/test.dart';
import 'package:poe/src/poifs/filesystem/poifs_file_system.dart';
import 'package:poe/src/poifs/macros/ms_ovba_compression.dart';
import 'package:poe/src/poifs/macros/vba_macro_reader.dart';
import 'package:poe/src/common/zip/zip_archive.dart';

void main() {
  group('VBA Macro Reader & MS-OVBA Compression', () {
    test('MsOvbaCompression compress and decompress raw chunk', () {
      final text = 'Attribute VB_Name = "Module1"\nSub Hello()\n    MsgBox "Hello from Antigravity!"\nEnd Sub\n';
      final rawBytes = Uint8List.fromList(utf8.encode(text));
      final compressed = MsOvbaCompression.compress(rawBytes);

      expect(compressed[0], equals(0x01)); // MS-OVBA header
      final decompressed = MsOvbaCompression.decompress(compressed);
      expect(utf8.decode(decompressed), equals(text));
    });

    test('MsOvbaCompression decompress with RLE tokens', () {
      final builder = BytesBuilder();
      builder.addByte(0x01); // Header

      final text = 'Sub Test()';
      final textBytes = ascii.encode(text);

      final chunkSize = 1 + textBytes.length;
      final chunkHeader = 0xB000 | (chunkSize - 1);
      builder.addByte(chunkHeader & 0xFF);
      builder.addByte((chunkHeader >> 8) & 0xFF);

      // Token flag: all 8 bits 0 (all literals)
      builder.addByte(0x00);
      builder.add(textBytes.sublist(0, 8));

      final compressed = builder.toBytes();
      final decompressed = MsOvbaCompression.decompress(compressed);
      expect(ascii.decode(decompressed), equals('Sub Test'));
    });

    test('VBAMacroReader extracts VBA macro from POIFS container', () {
      // Build synthetic dir stream
      final dirBuilder = BytesBuilder();
      // MODULE_NAME (0x0019)
      final modName = ascii.encode('Module1');
      dirBuilder.addByte(0x19);
      dirBuilder.addByte(0x00);
      final lenBytes = ByteData(4)..setInt32(0, modName.length, Endian.little);
      dirBuilder.add(lenBytes.buffer.asUint8List());
      dirBuilder.add(modName);

      // MODULE_STREAM_NAME (0x001A)
      dirBuilder.addByte(0x1A);
      dirBuilder.addByte(0x00);
      dirBuilder.add(lenBytes.buffer.asUint8List());
      dirBuilder.add(modName);

      // MODULE_OFFSET (0x0031) - offset 0
      dirBuilder.addByte(0x31);
      dirBuilder.addByte(0x00);
      final offLenBytes = ByteData(4)..setInt32(0, 4, Endian.little);
      dirBuilder.add(offLenBytes.buffer.asUint8List());
      final offsetBytes = ByteData(4)..setInt32(0, 0, Endian.little);
      dirBuilder.add(offsetBytes.buffer.asUint8List());

      // MODULE_TYPE_PROCEDURAL (0x0021)
      dirBuilder.addByte(0x21);
      dirBuilder.addByte(0x00);
      final emptyLen = ByteData(4)..setInt32(0, 0, Endian.little);
      dirBuilder.add(emptyLen.buffer.asUint8List());

      // DIR_STREAM_TERMINATOR (0x0010)
      dirBuilder.addByte(0x10);
      dirBuilder.addByte(0x00);
      dirBuilder.add(emptyLen.buffer.asUint8List());

      final dirRaw = dirBuilder.toBytes();
      final dirCompressed = MsOvbaCompression.compress(dirRaw);

      // Module code
      final vbaCode = 'Sub Auto_Open()\n    MsgBox "Active!"\nEnd Sub\n';
      final codeCompressed = MsOvbaCompression.compress(Uint8List.fromList(ascii.encode(vbaCode)));

      // Create POIFS package
      final packageBytes = POIFSFileSystem.createPackage({
        'dir': dirCompressed,
        'Module1': codeCompressed,
      });

      final reader = VBAMacroReader.fromBytes(packageBytes);
      final macros = reader.readMacros();

      expect(macros.containsKey('Module1'), isTrue);
      expect(macros['Module1'], contains('Sub Auto_Open()'));
    });

    test('VBAMacroReader extracts VBA macro from OOXML package', () {
      final dirBuilder = BytesBuilder();
      final modName = ascii.encode('ThisWorkbook');
      dirBuilder.addByte(0x19);
      dirBuilder.addByte(0x00);
      final lenBytes = ByteData(4)..setInt32(0, modName.length, Endian.little);
      dirBuilder.add(lenBytes.buffer.asUint8List());
      dirBuilder.add(modName);

      dirBuilder.addByte(0x31);
      dirBuilder.addByte(0x00);
      final offLenBytes = ByteData(4)..setInt32(0, 4, Endian.little);
      dirBuilder.add(offLenBytes.buffer.asUint8List());
      final offsetBytes = ByteData(4)..setInt32(0, 0, Endian.little);
      dirBuilder.add(offsetBytes.buffer.asUint8List());

      dirBuilder.addByte(0x10);
      dirBuilder.addByte(0x00);
      final emptyLen = ByteData(4)..setInt32(0, 0, Endian.little);
      dirBuilder.add(emptyLen.buffer.asUint8List());

      final dirCompressed = MsOvbaCompression.compress(dirBuilder.toBytes());
      final codeCompressed = MsOvbaCompression.compress(Uint8List.fromList(ascii.encode("Private Sub Workbook_Open()\nEnd Sub")));

      final vbaProjectBin = POIFSFileSystem.createPackage({
        'dir': dirCompressed,
        'ThisWorkbook': codeCompressed,
      });

      // Put into ZIP archive
      final zip = ZipArchive();
      zip.setFile('xl/vbaProject.bin', vbaProjectBin);
      final zipBytes = zip.encode();

      final reader = VBAMacroReader.fromBytes(zipBytes);
      final macros = reader.readMacros();

      expect(macros.containsKey('ThisWorkbook'), isTrue);
      expect(macros['ThisWorkbook'], contains('Private Sub Workbook_Open()'));
    });
  });
}

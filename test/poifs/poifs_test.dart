// Testes da Fase 8.10a — POIFS (Container de arquivos OLE2 / CFB)

import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:poe/src/poifs/property/property_table.dart';
import 'package:poe/src/poifs/storage/bat_block.dart';
import 'package:poe/src/poifs/storage/header_block.dart';
import 'package:test/test.dart';

void main() {
  group('FileMagic', () {
    test('identifica OLE2, OOXML ZIP e XML', () {
      final ole2Bytes = Uint8List.fromList([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]);
      final zipBytes = Uint8List.fromList([0x50, 0x4B, 0x03, 0x04, 0x00, 0x00, 0x00, 0x00]);
      final xmlBytes = Uint8List.fromList([0x3C, 0x3F, 0x78, 0x6D, 0x6C]);
      final randomBytes = Uint8List.fromList([0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07]);

      expect(FileMagic.valueOf(ole2Bytes), FileMagic.ole2);
      expect(FileMagic.valueOf(zipBytes), FileMagic.ooxml);
      expect(FileMagic.valueOf(xmlBytes), FileMagic.xml);
      expect(FileMagic.valueOf(randomBytes), FileMagic.unknown);
    });
  });

  group('POIFSFileSystem (OLE2 CFB Container)', () {
    test('constrói e decodifica um pacote OLE2 programático com documento em Mini Stream', () {
      // 1. Criar propriedades: Root + Document "Workbook"
      final root = RootProperty(startBlock: 0, size: 512);
      final doc = DocumentProperty(
        name: 'Workbook',
        startBlock: 0,
        size: 50,
      );
      root.children.add(doc);
      root.childPropertyIndex = 1;

      final propTable = PropertyTable.parse(Uint8List.fromList([
        ...root.toBytes(),
        ...doc.toBytes(),
      ]));
      final propBytes = propTable.toBytes();

      // 2. Setor 0: Mini stream (50 bytes com "CONTEUDO_WORKBOOK_MINI_STREAM")
      final miniStreamContent = Uint8List(512);
      final textBytes = 'CONTEUDO_WORKBOOK_MINI_STREAM'.codeUnits;
      miniStreamContent.setRange(0, textBytes.length, textBytes);

      // 3. Setor 1: Tabela de propriedades (128 bytes * 2 = 256 bytes)
      final sector1 = Uint8List(512);
      sector1.setRange(0, propBytes.length, propBytes);

      // 4. Setor 2: Setor FAT (FAT array: setor 0 -> END_CHAIN, setor 1 -> END_CHAIN, setor 2 -> FAT_SECTOR, setor 3 -> END_CHAIN)
      final bat = BATBlock([
        BATConstants.endOfChain, // setor 0 (Mini Stream)
        BATConstants.endOfChain, // setor 1 (Propriedades)
        BATConstants.fatSector,  // setor 2 (Setor FAT)
        BATConstants.endOfChain, // setor 3 (Mini FAT)
      ]);
      final sector2 = bat.toBytes(512);

      // 5. Setor 3: Mini FAT (mini-setor 0 -> END_CHAIN)
      final miniBat = BATBlock([BATConstants.endOfChain]);
      final sector3 = miniBat.toBytes(512);

      // 6. Bloco de cabeçalho
      final header = HeaderBlock(
        bigBlockSize: 512,
        bATCount: 1,
        propertyStart: 1,
        sbatStart: 3,
        sbatCount: 1,
        xbatStart: -2,
        xbatCount: 0,
        bATArray: [2],
      );
      final headerBytes = header.toBytes();

      // Montar arquivo OLE2 completo (Header + Setores 0, 1, 2, 3)
      final ole2Bytes = Uint8List.fromList([
        ...headerBytes,
        ...miniStreamContent, // setor 0 (offset 512)
        ...sector1,           // setor 1 (offset 1024)
        ...sector2,           // setor 2 (offset 1536)
        ...sector3,           // setor 3 (offset 2048)
      ]);

      // Decodificar via POIFSFileSystem
      final fs = POIFSFileSystem.open(ole2Bytes);
      expect(fs.hasEntry('Workbook'), isTrue);

      final stream = fs.createDocumentInputStream('Workbook');
      expect(stream.available, 50);

      final readBuf = Uint8List(50);
      stream.readFully(readBuf);
      final readStr = String.fromCharCodes(readBuf);
      expect(readStr.startsWith('CONTEUDO_WORKBOOK_MINI_STREAM'), isTrue);
    });
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

void main() {
  group('POIFS Multi-Stream Package Creation', () {
    test('createPackage round-trip with mini streams and regular streams', () {
      final stream1 = Uint8List.fromList(utf8.encode('Pequeno stream de teste < 4096 bytes'));
      final stream2 = Uint8List(5000)..fillRange(0, 5000, 0x42); // >= 4096 bytes

      final pkgBytes = POIFSFileSystem.createPackage({
        'ShortStream': stream1,
        'BigStream': stream2,
      });

      expect(FileMagic.valueOf(pkgBytes), equals(FileMagic.ole2));

      final fs = POIFSFileSystem.open(pkgBytes);
      expect(fs.hasEntry('ShortStream'), isTrue);
      expect(fs.hasEntry('BigStream'), isTrue);

      final read1 = fs.createDocumentInputStream('ShortStream').data;
      final read2 = fs.createDocumentInputStream('BigStream').data;

      expect(read1, equals(stream1));
      expect(read2, equals(stream2));
    });
  });

  group('Agile & Standard Encryption Roundtrip', () {
    test('AgileEncryptor -> AgileDecryptor', () {
      final sampleZip = Uint8List.fromList(utf8.encode('PK\x03\x04ConteudoZipFalsoDePlanilhaXlsxQueSeraCifradaEmAgileComSha512!'));
      const password = 'SegredoForte2026!';

      final info = EncryptionInfo(EncryptionMode.agile);
      final encryptor = Encryptor.getInstance(info);

      final streams = encryptor.encrypt(sampleZip, password);
      expect(streams.containsKey('EncryptionInfo'), isTrue);
      expect(streams.containsKey('EncryptedPackage'), isTrue);

      final ole2 = POIFSFileSystem.createPackage(streams);
      final fs = POIFSFileSystem.open(ole2);

      final infoRead = EncryptionInfo.fromFileSystem(fs);
      expect(infoRead.mode, equals(EncryptionMode.agile));

      final decryptor = Decryptor.getInstance(infoRead);
      expect(decryptor.verifyPassword('SenhaErrada'), isFalse);
      expect(decryptor.verifyPassword(password), isTrue);

      final decrypted = decryptor.getData(fs);
      expect(decrypted, equals(sampleZip));
    });

    test('StandardEncryptor -> StandardDecryptor', () {
      final sampleZip = Uint8List.fromList(utf8.encode('PK\x03\x04ConteudoZipPadraoECBComSha1!'));
      const password = 'StandardPassword123';

      final info = EncryptionInfo(EncryptionMode.standard);
      final encryptor = Encryptor.getInstance(info);

      final streams = encryptor.encrypt(sampleZip, password);
      expect(streams.containsKey('EncryptionInfo'), isTrue);
      expect(streams.containsKey('EncryptedPackage'), isTrue);

      final ole2 = POIFSFileSystem.createPackage(streams);
      final fs = POIFSFileSystem.open(ole2);

      final infoRead = EncryptionInfo.fromFileSystem(fs);
      expect(infoRead.mode, equals(EncryptionMode.standard));

      final decryptor = Decryptor.getInstance(infoRead);
      expect(decryptor.verifyPassword('SenhaIncorreta'), isFalse);
      expect(decryptor.verifyPassword(password), isTrue);

      final decrypted = decryptor.getData(fs);
      expect(decrypted, equals(sampleZip));
    });
  });

  group('XSSFWorkbook Password-Protected Save & Read', () {
    test('XSSFWorkbook saveToBytes with Agile password encryption', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Confidencial');
      sheet.createRow(0).createCell(0).setCellValue('Relatorio Executivo Protegido');
      sheet.getRow(0)!.createCell(1).setCellValue(99999.50);

      const password = 'MinhaSenhaUltraSegura';
      final encryptedBytes = wb.saveToBytes(password: password);

      // Deve ser um contêiner OLE2
      expect(FileMagic.valueOf(encryptedBytes), equals(FileMagic.ole2));

      // Tentar abrir sem senha ou com senha errada deve falhar
      expect(
        () => WorkbookFactory.create(encryptedBytes, password: 'SenhaErrada123'),
        throwsA(isA<FormatException>()),
      );

      // Abrir com a senha correta
      final decryptedWb = WorkbookFactory.create(encryptedBytes, password: password);
      expect(decryptedWb.numberOfSheets, equals(1));
      final s = decryptedWb.getSheet('Confidencial')!;
      expect(s.getRow(0)!.getCell(0)!.stringCellValue, equals('Relatorio Executivo Protegido'));
      expect(s.getRow(0)!.getCell(1)!.numericCellValue, equals(99999.50));
    });

    test('XSSFWorkbook saveToBytes with VelvetSweatshop default password', () {
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Aberto');
      sheet.createRow(0).createCell(0).setCellValue('Livre para leitura automatica');

      final encryptedBytes = wb.saveToBytes(password: Decryptor.DEFAULT_PASSWORD);

      // Leitura sem especificar senha deve abrir via VelvetSweatshop
      final decryptedWb = WorkbookFactory.create(encryptedBytes);
      final s = decryptedWb.getSheet('Aberto')!;
      expect(s.getRow(0)!.getCell(0)!.stringCellValue, equals('Livre para leitura automatica'));
    });
  });
}

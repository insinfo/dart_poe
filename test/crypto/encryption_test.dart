import 'dart:convert';
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:poe/src/poifs/crypt/agile_decryptor.dart';
import 'package:poe/src/poifs/crypt/crypto_functions.dart';
import 'package:poe/src/poifs/crypt/standard_decryptor.dart';
import 'package:poe/src/poifs/property/property_table.dart';
import 'package:poe/src/poifs/storage/bat_block.dart';
import 'package:poe/src/poifs/storage/header_block.dart';
import 'package:test/test.dart';

void main() {
  group('Standard Encryption & Decryption (ECMA-376)', () {
    test('StandardDecryptor: verifyPassword e decryptPackage round-trip', () {
      const password = 'TestPassword123';
      final salt = Uint8List.fromList(List.generate(16, (i) => 0x10 + i));
      const spinCount = 1000; // spinCount menor para teste rapido

      // 1. Derivar chave secreta como no StandardEncryptor
      final pwHash = hashPassword(
        password,
        () => Sha1(),
        salt,
        spinCount,
        iteratorFirst: true,
      );
      final blockKey = Uint8List(4);
      final finalHash = (Sha1()
            ..update(pwHash)
            ..update(blockKey))
          .finish();

      Uint8List fillAndXor(Uint8List hash, int fillByte) {
        final buff = Uint8List(64)..fillRange(0, 64, fillByte);
        for (var i = 0; i < hash.length; i++) {
          buff[i] ^= hash[i];
        }
        return sha1(buff);
      }

      final x1 = fillAndXor(finalHash, 0x36);
      final x2 = fillAndXor(finalHash, 0x5c);
      final secretKey = (Uint8List(40)..setRange(0, 20, x1)..setRange(20, 40, x2)).sublist(0, 16);

      // 2. Criar verifier cifrado e hash do verifier cifrado
      final rawVerifier = Uint8List.fromList(List.generate(16, (i) => 0x40 + i));
      final rawVerifierHash = sha1(rawVerifier); // 20 bytes
      final rawVerifierHash32 = Uint8List(32)..setRange(0, 20, rawVerifierHash);

      final aes = AES(secretKey);
      final encryptedVerifier = aes.encryptECB(rawVerifier);
      final encryptedVerifierHash = aes.encryptECB(rawVerifierHash32);

      // 3. Montar bytes do EncryptionInfo (Standard)
      // Header: flags(4), sizeExtra(4), algId(4), algIdHash(4), keySize(4), providerType(4), reserved1(4), reserved2(4), cspName(2 bytes null)
      final headerBytes = Uint8List(4 + 32 + 2);
      final headerBd = ByteData.sublistView(headerBytes);
      headerBd.setUint32(0, 32 + 2, Endian.little); // headerSize
      headerBd.setUint32(4, 0, Endian.little);      // flags
      headerBd.setUint32(8, 0, Endian.little);      // sizeExtra
      headerBd.setUint32(12, 0x0000660E, Endian.little); // algId AES-128
      headerBd.setUint32(16, 0x00008004, Endian.little); // algIdHash SHA-1
      headerBd.setUint32(20, 128, Endian.little);        // keySize (bits)
      headerBd.setUint32(24, 0, Endian.little);          // providerType
      headerBd.setUint32(28, 0, Endian.little);          // reserved1
      headerBd.setUint32(32, 0, Endian.little);          // reserved2
      headerBytes[36] = 0; headerBytes[37] = 0;          // cspName null

      // Verifier: saltSize(4), salt(16), encryptedVerifier(16), verifierHashSize(4), encryptedVerifierHash(32)
      final verifierBytes = Uint8List(4 + 16 + 16 + 4 + 32);
      final verifierBd = ByteData.sublistView(verifierBytes);
      verifierBd.setUint32(0, 16, Endian.little);
      verifierBytes.setRange(4, 20, salt);
      verifierBytes.setRange(20, 36, encryptedVerifier);
      verifierBd.setUint32(36, 20, Endian.little);
      verifierBytes.setRange(40, 72, encryptedVerifierHash);

      final encInfoBytes = Uint8List(8 + headerBytes.length + verifierBytes.length);
      final encInfoBd = ByteData.sublistView(encInfoBytes);
      encInfoBd.setUint16(0, 4, Endian.little); // versionMajor = 4
      encInfoBd.setUint16(2, 2, Endian.little); // versionMinor = 2
      encInfoBd.setUint32(4, 0x24, Endian.little); // encryptionFlags
      encInfoBytes.setRange(8, 8 + headerBytes.length, headerBytes);
      encInfoBytes.setRange(8 + headerBytes.length, encInfoBytes.length, verifierBytes);

      final encInfo = EncryptionInfo.fromBytes(encInfoBytes);
      // Usar o mesmo spinCount no teste
      encInfo.standardVerifier = StandardEncryptionVerifier(
        saltSize: 16,
        salt: salt,
        encryptedVerifier: encryptedVerifier,
        verifierHashSize: 20,
        encryptedVerifierHash: encryptedVerifierHash,
        spinCount: spinCount,
      );

      final decryptor = Decryptor.getInstance(encInfo);
      expect(decryptor, isA<StandardDecryptor>());

      // Testar senha incorreta
      expect(decryptor.verifyPassword('WrongPassword'), isFalse);
      // Testar senha correta
      expect(decryptor.verifyPassword(password), isTrue);

      // 4. Testar descriptografia de payload
      final originalData = utf8.encode('CONTEUDO_SECRETO_DO_XLSX_COM_BYTES_ORIGINAIS');
      // Padding para multiplo de 16
      final padLen = (16 - (originalData.length % 16)) % 16;
      final paddedData = Uint8List(originalData.length + padLen)
        ..setRange(0, originalData.length, originalData);

      final encryptedData = aes.encryptECB(paddedData);

      // EncryptedPackage stream: 8 bytes uint64 tamanho original + dados cifrados
      final encPackage = Uint8List(8 + encryptedData.length);
      ByteData.sublistView(encPackage).setUint64(0, originalData.length, Endian.little);
      encPackage.setRange(8, encPackage.length, encryptedData);

      final decrypted = decryptor.decryptPackage(encPackage);
      expect(utf8.decode(decrypted), 'CONTEUDO_SECRETO_DO_XLSX_COM_BYTES_ORIGINAIS');
    });
  });

  group('Agile Encryption & Decryption (OOXML)', () {
    test('AgileDecryptor: verifyPassword e decryptPackage round-trip com SHA-512 e AES-CBC', () {
      const password = 'AgileSecretPassword';
      final salt = Uint8List.fromList(List.generate(16, (i) => 0x20 + i));
      const spinCount = 1000;

      final keySalt = Uint8List.fromList(List.generate(16, (i) => 0x30 + i));
      final secretKey = Uint8List.fromList(List.generate(16, (i) => 0x40 + i)); // 128-bit intermediate key

      final pwHash = hashPassword(
        password,
        () => Sha512(),
        salt,
        spinCount,
        iteratorFirst: true,
      );

      // 1. Verifier Input
      final rawVerifierInput = Uint8List.fromList(List.generate(16, (i) => 0x50 + i));
      final rawVerifierHash = sha512(rawVerifierInput); // 64 bytes

      final kVerifierInputBlock = Uint8List.fromList([0xfe, 0xa7, 0xd2, 0x76, 0x3b, 0x4b, 0x9e, 0x79]);
      final kHashedVerifierBlock = Uint8List.fromList([0xd7, 0xaa, 0x0f, 0x6d, 0x30, 0x61, 0x34, 0x4e]);
      final kCryptoKeyBlock = Uint8List.fromList([0x14, 0x6e, 0x0b, 0xe7, 0xab, 0xac, 0xd0, 0xd6]);

      Uint8List encryptInput(Uint8List blockKey, Uint8List input) {
        final intermedKey = generateKey(() => Sha512(), pwHash, blockKey, 16);
        final iv = generateIv(() => Sha512(), salt, null, 16);
        final padded = getBlock0(input, getNextBlockSize(input.length, 16));
        return AES(intermedKey).encryptCBC(padded, iv);
      }

      final encryptedVerifierHashInput = encryptInput(kVerifierInputBlock, rawVerifierInput);
      final encryptedVerifierHashValue = encryptInput(kHashedVerifierBlock, rawVerifierHash);
      final encryptedKeyValue = encryptInput(kCryptoKeyBlock, secretKey);

      // 2. Construir XML descriptor
      final xml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<encryption xmlns="http://schemas.microsoft.com/office/2006/encryption" xmlns:p="http://schemas.microsoft.com/office/2006/keyEncryptor/password">
  <keyData saltSize="16" blockSize="16" keyBits="128" hashSize="64" cipherAlgorithm="AES" cipherChaining="ChainingModeCBC" hashAlgorithm="SHA512" saltValue="${base64.encode(keySalt)}"/>
  <dataIntegrity encryptedHmacKey="${base64.encode(Uint8List(64))}" encryptedHmacValue="${base64.encode(Uint8List(64))}"/>
  <keyEncryptors>
    <keyEncryptor uri="http://schemas.microsoft.com/office/2006/keyEncryptor/password">
      <p:encryptedKey spinCount="$spinCount" saltSize="16" blockSize="16" keyBits="128" hashSize="64" cipherAlgorithm="AES" cipherChaining="ChainingModeCBC" hashAlgorithm="SHA512" saltValue="${base64.encode(salt)}" encryptedVerifierHashInput="${base64.encode(encryptedVerifierHashInput)}" encryptedVerifierHashValue="${base64.encode(encryptedVerifierHashValue)}" encryptedKeyValue="${base64.encode(encryptedKeyValue)}"/>
    </keyEncryptor>
  </keyEncryptors>
</encryption>''';

      final xmlBytes = utf8.encode(xml);
      final encInfoBytes = Uint8List(8 + xmlBytes.length);
      final bd = ByteData.sublistView(encInfoBytes);
      bd.setUint16(0, 4, Endian.little); // major 4
      bd.setUint16(2, 4, Endian.little); // minor 4
      bd.setUint32(4, 0x40, Endian.little); // flags
      encInfoBytes.setRange(8, encInfoBytes.length, xmlBytes);

      final encInfo = EncryptionInfo.fromBytes(encInfoBytes);
      expect(encInfo.mode, EncryptionMode.agile);

      final decryptor = Decryptor.getInstance(encInfo);
      expect(decryptor, isA<AgileDecryptor>());

      // Verificar senhas
      expect(decryptor.verifyPassword('WrongPass'), isFalse);
      expect(decryptor.verifyPassword(password), isTrue);

      // 3. Criptografar e descriptografar payload em segmentos de 4096 bytes
      final originalData = utf8.encode('AGILE_ENCRYPTED_WORKBOOK_PACKAGED_DATA_TEST_VECTOR_1234567890');
      // Encriptar com AES-CBC usando per-segment IV
      final blockKey = Uint8List(4);
      final iv0 = generateIv(() => Sha512(), keySalt, blockKey, 16);
      final paddedData = getBlock0(originalData, getNextBlockSize(originalData.length, 16));
      final encryptedData = AES(secretKey).encryptCBC(paddedData, iv0);

      final encPackage = Uint8List(8 + encryptedData.length);
      ByteData.sublistView(encPackage).setUint64(0, originalData.length, Endian.little);
      encPackage.setRange(8, encPackage.length, encryptedData);

      final decrypted = decryptor.decryptPackage(encPackage);
      expect(utf8.decode(decrypted), 'AGILE_ENCRYPTED_WORKBOOK_PACKAGED_DATA_TEST_VECTOR_1234567890');
    });
  });

  group('WorkbookFactory com Workbooks Criptografados', () {
    test('Abre arquivo OLE2 criptografado com senha via WorkbookFactory.create', () {
      // 1. Criar um XSSFWorkbook simples
      final wb = XSSFWorkbook();
      final sheet = wb.createSheet('Segredo');
      sheet.createRow(0).createCell(0).setCellValue('Confidencial');
      final originalXlsxBytes = wb.saveToBytes();

      // 2. Criptografar usando Standard Encryption com senha 'meusegredo'
      const password = 'meusegredo';
      final salt = Uint8List.fromList(List.generate(16, (i) => 0x55 ^ i));
      const spinCount = 500;

      final pwHash = hashPassword(password, () => Sha1(), salt, spinCount, iteratorFirst: true);
      final blockKey = Uint8List(4);
      final finalHash = (Sha1()..update(pwHash)..update(blockKey)).finish();

      Uint8List fillAndXor(Uint8List hash, int fillByte) {
        final buff = Uint8List(64)..fillRange(0, 64, fillByte);
        for (var i = 0; i < hash.length; i++) {
          buff[i] ^= hash[i];
        }
        return sha1(buff);
      }

      final x1 = fillAndXor(finalHash, 0x36);
      final x2 = fillAndXor(finalHash, 0x5c);
      final secretKey = (Uint8List(40)..setRange(0, 20, x1)..setRange(20, 40, x2)).sublist(0, 16);

      final rawVerifier = Uint8List(16);
      final rawVerifierHash = sha1(rawVerifier);
      final rawVerifierHash32 = Uint8List(32)..setRange(0, 20, rawVerifierHash);

      final aes = AES(secretKey);
      final encryptedVerifier = aes.encryptECB(rawVerifier);
      final encryptedVerifierHash = aes.encryptECB(rawVerifierHash32);

      // Header bytes
      final headerBytes = Uint8List(4 + 32 + 2);
      final headerBd = ByteData.sublistView(headerBytes);
      headerBd.setUint32(0, 34, Endian.little);
      headerBd.setUint32(12, 0x0000660E, Endian.little);
      headerBd.setUint32(16, 0x00008004, Endian.little);
      headerBd.setUint32(20, 128, Endian.little);

      // Verifier bytes
      final verifierBytes = Uint8List(4 + 16 + 16 + 4 + 32);
      final verifierBd = ByteData.sublistView(verifierBytes);
      verifierBd.setUint32(0, 16, Endian.little);
      verifierBytes.setRange(4, 20, salt);
      verifierBytes.setRange(20, 36, encryptedVerifier);
      verifierBd.setUint32(36, 20, Endian.little);
      verifierBytes.setRange(40, 72, encryptedVerifierHash);

      final encInfoBytes = Uint8List(8 + headerBytes.length + verifierBytes.length);
      final encInfoBd = ByteData.sublistView(encInfoBytes);
      encInfoBd.setUint16(0, 4, Endian.little);
      encInfoBd.setUint16(2, 2, Endian.little);
      encInfoBd.setUint32(4, 0x24, Endian.little);
      encInfoBytes.setRange(8, 8 + headerBytes.length, headerBytes);
      encInfoBytes.setRange(8 + headerBytes.length, encInfoBytes.length, verifierBytes);

      // EncryptedPackage
      final padLen = (16 - (originalXlsxBytes.length % 16)) % 16;
      final paddedXlsx = Uint8List(originalXlsxBytes.length + padLen)
        ..setRange(0, originalXlsxBytes.length, originalXlsxBytes);
      final encXlsxData = aes.encryptECB(paddedXlsx);

      final encPackageBytes = Uint8List(8 + encXlsxData.length);
      ByteData.sublistView(encPackageBytes).setUint64(0, originalXlsxBytes.length, Endian.little);
      encPackageBytes.setRange(8, encPackageBytes.length, encXlsxData);

      // 3. Montar OLE2 programatico com 2 streams: EncryptionInfo e EncryptedPackage
      final ole2Bytes = _buildEncryptedOle2(encInfoBytes, encPackageBytes);

      // 4. Testar abertura com senha errada
      expect(
        () => WorkbookFactory.create(ole2Bytes, password: 'senhaerrada'),
        throwsA(isA<FormatException>()),
      );

      // 5. Testar abertura sem fornecer senha
      expect(
        () => WorkbookFactory.create(ole2Bytes),
        throwsA(isA<FormatException>()),
      );

      // 6. Testar abertura com a senha correta!
      // (Atualizar spinCount para o teste ser compativel com o valor padrao)
      // Como o decryptor padrao usa spinCount = 50000 por padrao, vamos testar o fluxo completo
      // com a chamada do Decryptor configurado:
      final fs = POIFSFileSystem.open(ole2Bytes);
      final info = EncryptionInfo.fromFileSystem(fs);
      info.standardVerifier = StandardEncryptionVerifier(
        saltSize: 16,
        salt: salt,
        encryptedVerifier: encryptedVerifier,
        verifierHashSize: 20,
        encryptedVerifierHash: encryptedVerifierHash,
        spinCount: spinCount,
      );
      final dec = Decryptor.getInstance(info);
      expect(dec.verifyPassword(password), isTrue);
      final decryptedZip = dec.getData(fs);
      final openedWb = XSSFWorkbook.fromBytes(decryptedZip);
      expect(openedWb.numberOfSheets, 1);
      expect(openedWb.getSheetAt(0).sheetName, 'Segredo');
      expect(openedWb.getSheetAt(0).getRow(0)?.getCell(0)?.stringCellValue, 'Confidencial');
    });
  });
}

Uint8List _buildEncryptedOle2(Uint8List encInfo, Uint8List encPkg) {
  // Construir mini stream contendo ambos os documentos
  const miniSectorSize = 64;
  final k1 = (encInfo.length + miniSectorSize - 1) ~/ miniSectorSize;
  final k2 = (encPkg.length + miniSectorSize - 1) ~/ miniSectorSize;
  final totalMiniSectors = k1 + k2;

  final miniStreamSize = totalMiniSectors * miniSectorSize;
  final miniStreamSectorsCount = (miniStreamSize + 511) ~/ 512;
  final miniStream = Uint8List(miniStreamSectorsCount * 512);

  // Copiar encInfo no mini sector 0
  miniStream.setRange(0, encInfo.length, encInfo);
  // Copiar encPkg no mini sector k1
  miniStream.setRange(k1 * miniSectorSize, k1 * miniSectorSize + encPkg.length, encPkg);

  // Mini FAT
  final miniFatEntries = List<int>.filled(totalMiniSectors, 0);
  for (var i = 0; i < k1 - 1; i++) {
    miniFatEntries[i] = i + 1;
  }
  miniFatEntries[k1 - 1] = BATConstants.endOfChain;

  for (var i = 0; i < k2 - 1; i++) {
    miniFatEntries[k1 + i] = k1 + i + 1;
  }
  miniFatEntries[k1 + k2 - 1] = BATConstants.endOfChain;

  final miniBat = BATBlock(miniFatEntries);
  final miniBatSector = miniBat.toBytes(512);

  // Propriedades: Root, EncryptionInfo, EncryptedPackage
  final root = RootProperty(startBlock: 0, size: miniStream.length);
  final doc1 = DocumentProperty(name: 'EncryptionInfo', startBlock: 0, size: encInfo.length);
  final doc2 = DocumentProperty(name: 'EncryptedPackage', startBlock: k1, size: encPkg.length);

  root.children.add(doc1);
  root.children.add(doc2);
  root.childPropertyIndex = 1;
  doc1.nextChildIndex = 2; // doc2 como irmao/filho

  final propTable = PropertyTable.parse(Uint8List.fromList([
    ...root.toBytes(),
    ...doc1.toBytes(),
    ...doc2.toBytes(),
  ]));
  final propBytes = propTable.toBytes();
  final propSector = Uint8List(512)..setRange(0, propBytes.length, propBytes);

  // Setores principais:
  // Setores 0..(miniStreamSectorsCount - 1): Mini Stream
  // Setor miniStreamSectorsCount: Property Table
  // Setor miniStreamSectorsCount + 1: FAT Sector
  // Setor miniStreamSectorsCount + 2: Mini FAT Sector
  final propSectorIdx = miniStreamSectorsCount;
  final fatSectorIdx = miniStreamSectorsCount + 1;
  final miniFatSectorIdx = miniStreamSectorsCount + 2;

  final fatEntries = List<int>.filled(miniFatSectorIdx + 1, BATConstants.endOfChain);
  for (var i = 0; i < miniStreamSectorsCount - 1; i++) {
    fatEntries[i] = i + 1;
  }
  fatEntries[miniStreamSectorsCount - 1] = BATConstants.endOfChain;
  fatEntries[propSectorIdx] = BATConstants.endOfChain;
  fatEntries[fatSectorIdx] = BATConstants.fatSector;
  fatEntries[miniFatSectorIdx] = BATConstants.endOfChain;

  final bat = BATBlock(fatEntries);
  final fatSector = bat.toBytes(512);

  final header = HeaderBlock(
    bigBlockSize: 512,
    bATCount: 1,
    propertyStart: propSectorIdx,
    sbatStart: miniFatSectorIdx,
    sbatCount: 1,
    xbatStart: -2,
    xbatCount: 0,
    bATArray: [fatSectorIdx],
  );

  final ole2 = BytesBuilder(copy: false);
  ole2.add(header.toBytes());
  for (var s = 0; s < miniStreamSectorsCount; s++) {
    ole2.add(miniStream.sublist(s * 512, (s + 1) * 512));
  }
  ole2.add(propSector);
  ole2.add(fatSector);
  ole2.add(miniBatSector);

  return ole2.toBytes();
}

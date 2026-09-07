// Port of org.apache.poi.poifs.crypt.agile.AgileEncryptor
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import '../../common/crypto/aes.dart';
import '../../common/crypto/hmac.dart';
import '../../common/crypto/sha512.dart';
import '../../common/io/little_endian.dart';
import 'crypto_functions.dart';
import 'encryptor.dart';

class AgileEncryptor extends Encryptor {
  static final Uint8List _kVerifierInputBlock =
      Uint8List.fromList([0xfe, 0xa7, 0xd2, 0x76, 0x3b, 0x4b, 0x9e, 0x79]);
  static final Uint8List _kHashedVerifierBlock =
      Uint8List.fromList([0xd7, 0xaa, 0x0f, 0x6d, 0x30, 0x61, 0x34, 0x4e]);
  static final Uint8List _kCryptoKeyBlock =
      Uint8List.fromList([0x14, 0x6e, 0x0b, 0xe7, 0xab, 0xac, 0xd0, 0xd6]);
  static final Uint8List _kIntegrityKeyBlock =
      Uint8List.fromList([0x5f, 0xb2, 0xad, 0x01, 0x0c, 0xb9, 0xe1, 0xf6]);
  static final Uint8List _kIntegrityValueBlock =
      Uint8List.fromList([0xa0, 0x67, 0x7f, 0x02, 0xb2, 0x2c, 0x84, 0x33]);

  AgileEncryptor(super.encryptionInfo);

  static Uint8List _randomBytes(int count) {
    final r = math.Random.secure();
    final out = Uint8List(count);
    for (var i = 0; i < count; i++) {
      out[i] = r.nextInt(256);
    }
    return out;
  }

  @override
  Map<String, Uint8List> encrypt(Uint8List plainPackageData, String password,
      {Uint8List? keySpecOverride,
      Uint8List? keySaltOverride,
      Uint8List? verifierSaltOverride,
      Uint8List? verifierOverride,
      Uint8List? integritySaltOverride,
      int spinCount = 100000}) {
    const blockSize = 16;
    const keySize = 16; // 128 bits
    const hashSize = 64; // SHA-512

    final verifierSalt = verifierSaltOverride ?? _randomBytes(blockSize);
    final verifier = verifierOverride ?? _randomBytes(blockSize);
    final keySalt = keySaltOverride ?? _randomBytes(blockSize);
    final keySpec = keySpecOverride ?? _randomBytes(keySize);
    final integritySalt = integritySaltOverride ?? _randomBytes(hashSize);

    // 1. Derivar hash da senha com spinCount
    final pwHash = hashPassword(
      password,
      () => Sha512(),
      verifierSalt,
      spinCount,
      iteratorFirst: true,
    );

    // 2. Encrypt verifier input
    final intermedKey1 =
        generateKey(() => Sha512(), pwHash, _kVerifierInputBlock, keySize);
    final ivVerifier =
        generateIv(() => Sha512(), verifierSalt, null, blockSize);
    final encryptedVerifier = AES(intermedKey1).encryptCBC(verifier, ivVerifier);

    // 3. Encrypt verifier hash
    final hashedVerifier = sha512(verifier);
    final intermedKey2 =
        generateKey(() => Sha512(), pwHash, _kHashedVerifierBlock, keySize);
    final encryptedVerifierHash =
        AES(intermedKey2).encryptCBC(hashedVerifier, ivVerifier);

    // 4. Encrypt intermediate secret key (keySpec)
    final intermedKey3 =
        generateKey(() => Sha512(), pwHash, _kCryptoKeyBlock, keySize);
    final encryptedKey = AES(intermedKey3).encryptCBC(keySpec, ivVerifier);

    // 5. Cifrar o pacote ZIP em blocos de 4096 bytes com IV derivado por bloco
    final streamSize = plainPackageData.length;
    final packageBuilder = BytesBuilder(copy: false);

    final streamSizeBuf = Uint8List(8);
    ByteData.sublistView(streamSizeBuf).setUint64(0, streamSize, Endian.little);
    packageBuilder.add(streamSizeBuf);

    final aesPackage = AES(keySpec);
    var inOffset = 0;
    var block = 0;
    final blockKey = Uint8List(4);
    final blockKeyBd = ByteData.sublistView(blockKey);

    while (inOffset < plainPackageData.length) {
      final remaining = plainPackageData.length - inOffset;
      final chunkSize = remaining >= 4096 ? 4096 : remaining;
      final chunk = plainPackageData.sublist(inOffset, inOffset + chunkSize);

      blockKeyBd.setUint32(0, block, Endian.little);
      final chunkIv =
          generateIv(() => Sha512(), keySalt, blockKey, blockSize);

      final nextBlockLen = getNextBlockSize(chunk.length, blockSize);
      final paddedChunk = getBlock0(chunk, nextBlockLen);
      final encChunk = aesPackage.encryptCBC(paddedChunk, chunkIv);

      packageBuilder.add(encChunk);

      inOffset += chunkSize;
      block++;
    }

    final encryptedPackageData = packageBuilder.toBytes();

    // 6. Integridade HMAC-SHA512
    final hmacValue = hmacSha512(integritySalt, encryptedPackageData);
    final nextHmacLen = getNextBlockSize(hmacValue.length, blockSize);
    final paddedHmac = getBlock0(hmacValue, nextHmacLen);

    final ivHmacValue =
        generateIv(() => Sha512(), keySalt, _kIntegrityValueBlock, blockSize);
    final encryptedHmacValue = aesPackage.encryptCBC(paddedHmac, ivHmacValue);

    final nextSaltLen = getNextBlockSize(integritySalt.length, blockSize);
    final paddedIntegritySalt = getBlock0(integritySalt, nextSaltLen);
    final ivHmacKey =
        generateIv(() => Sha512(), keySalt, _kIntegrityKeyBlock, blockSize);
    final encryptedHmacKey =
        aesPackage.encryptCBC(paddedIntegritySalt, ivHmacKey);

    // 7. Gerar XML <encryption>
    final xml = StringBuffer();
    xml.write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n');
    xml.write(
        '<encryption xmlns="http://schemas.microsoft.com/office/2006/encryption" xmlns:p="http://schemas.microsoft.com/office/2006/keyEncryptor/password">\n');
    xml.write(
        '  <keyData saltSize="$blockSize" blockSize="$blockSize" keyBits="${keySize * 8}" hashSize="$hashSize" cipherAlgorithm="AES" cipherChaining="ChainingModeCBC" hashAlgorithm="SHA512" saltValue="${base64.encode(keySalt)}"/>\n');
    xml.write(
        '  <dataIntegrity encryptedHmacKey="${base64.encode(encryptedHmacKey)}" encryptedHmacValue="${base64.encode(encryptedHmacValue)}"/>\n');
    xml.write('  <keyEncryptors>\n');
    xml.write(
        '    <keyEncryptor uri="http://schemas.microsoft.com/office/2006/keyEncryptor/password">\n');
    xml.write(
        '      <p:encryptedKey spinCount="$spinCount" saltSize="$blockSize" blockSize="$blockSize" keyBits="${keySize * 8}" hashSize="$hashSize" cipherAlgorithm="AES" cipherChaining="ChainingModeCBC" hashAlgorithm="SHA512" saltValue="${base64.encode(verifierSalt)}" encryptedVerifierHashInput="${base64.encode(encryptedVerifier)}" encryptedVerifierHashValue="${base64.encode(encryptedVerifierHash)}" encryptedKeyValue="${base64.encode(encryptedKey)}"/>\n');
    xml.write('    </keyEncryptor>\n');
    xml.write('  </keyEncryptors>\n');
    xml.write('</encryption>');

    final xmlBytes = utf8.encode(xml.toString());

    // 8. Stream EncryptionInfo: Header (8 bytes) + XML UTF-8
    final encInfoBuilder = BytesBuilder(copy: false);
    final infoHdr = Uint8List(8);
    LittleEndian.putShort(infoHdr, 0, 4); // versionMajor = 4
    LittleEndian.putShort(infoHdr, 2, 4); // versionMinor = 4
    LittleEndian.putInt(infoHdr, 4, 0x0040); // flags = 0x0040 (Agile)
    encInfoBuilder.add(infoHdr);
    encInfoBuilder.add(xmlBytes);

    return {
      'EncryptionInfo': encInfoBuilder.toBytes(),
      'EncryptedPackage': encryptedPackageData,
    };
  }
}

// Port of org.apache.poi.poifs.crypt.standard.StandardEncryptor
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../../common/crypto/aes.dart';
import '../../common/crypto/sha1.dart';
import '../../common/io/little_endian.dart';
import 'crypto_functions.dart';
import 'encryption_info.dart';
import 'encryptor.dart';
import 'standard_decryptor.dart';

class StandardEncryptor extends Encryptor {
  StandardEncryptor(super.encryptionInfo);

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
      {Uint8List? saltOverride,
      Uint8List? verifierOverride,
      int spinCount = 50000}) {
    const saltSize = 16;
    const keySize = 16; // 128 bits
    const verifierHashSize = 20; // SHA-1

    final salt = saltOverride ?? _randomBytes(saltSize);
    final verifier = verifierOverride ?? _randomBytes(16);

    final dummyVerifier = StandardEncryptionVerifier(
      saltSize: saltSize,
      salt: salt,
      encryptedVerifier: Uint8List(16),
      verifierHashSize: verifierHashSize,
      encryptedVerifierHash: Uint8List(32),
      spinCount: spinCount,
    );

    final secretKey = StandardDecryptor.generateSecretKey(
      password,
      dummyVerifier,
      keySize,
    );

    final aes = AES(secretKey);
    final encryptedVerifier = aes.encryptECB(verifier);

    final verifierHash = sha1(verifier);
    final paddedVerifierHash = getBlock0(verifierHash, 32);
    final encryptedVerifierHash = aes.encryptECB(paddedVerifierHash);

    // Cifrar pacote
    final streamSize = plainPackageData.length;
    final packageBuilder = BytesBuilder(copy: false);

    final streamSizeBuf = Uint8List(8);
    ByteData.sublistView(streamSizeBuf).setUint64(0, streamSize, Endian.little);
    packageBuilder.add(streamSizeBuf);

    final nextPaddedLen = getNextBlockSize(plainPackageData.length, 16);
    final paddedPlain = getBlock0(plainPackageData, nextPaddedLen);
    final encData = aes.encryptECB(paddedPlain);
    packageBuilder.add(encData);

    final encryptedPackageData = packageBuilder.toBytes();

    // Montar stream EncryptionInfo
    const cspName = 'Microsoft Enhanced RSA and AES Cryptographic Provider';
    final cspUnits = <int>[];
    for (final ch in cspName.codeUnits) {
      cspUnits.add(ch);
    }
    cspUnits.add(0); // null terminator

    final headerSize = 32 + (cspUnits.length * 2);
    final encInfoBuilder = BytesBuilder(copy: false);

    final infoHdr = Uint8List(8);
    LittleEndian.putShort(infoHdr, 0, 4); // versionMajor = 4
    LittleEndian.putShort(infoHdr, 2, 2); // versionMinor = 2
    LittleEndian.putInt(infoHdr, 4, 0x0024); // flags
    encInfoBuilder.add(infoHdr);

    final hdrBuf = Uint8List(4 + 32);
    LittleEndian.putInt(hdrBuf, 0, headerSize);
    LittleEndian.putInt(hdrBuf, 4, 0x0024); // flags
    LittleEndian.putInt(hdrBuf, 8, 0); // sizeExtra
    LittleEndian.putInt(hdrBuf, 12, 0x0000660E); // algId AES-128
    LittleEndian.putInt(hdrBuf, 16, 0x00008004); // algIdHash SHA-1
    LittleEndian.putInt(hdrBuf, 20, 128); // keySize
    LittleEndian.putInt(hdrBuf, 24, 0x00000018); // providerType PROV_RSA_AES
    LittleEndian.putInt(hdrBuf, 28, 0); // reserved1
    LittleEndian.putInt(hdrBuf, 32, 0); // reserved2
    encInfoBuilder.add(hdrBuf);

    final cspBuf = Uint8List(cspUnits.length * 2);
    for (var i = 0; i < cspUnits.length; i++) {
      LittleEndian.putUShort(cspBuf, i * 2, cspUnits[i]);
    }
    encInfoBuilder.add(cspBuf);

    // Verifier
    final verBuf = Uint8List(4 + saltSize + 16 + 4 + 32);
    var pos = 0;
    LittleEndian.putInt(verBuf, pos, saltSize);
    pos += 4;
    verBuf.setRange(pos, pos + saltSize, salt);
    pos += saltSize;
    verBuf.setRange(pos, pos + 16, encryptedVerifier);
    pos += 16;
    LittleEndian.putInt(verBuf, pos, verifierHashSize);
    pos += 4;
    verBuf.setRange(pos, pos + 32, encryptedVerifierHash);
    encInfoBuilder.add(verBuf);

    return {
      'EncryptionInfo': encInfoBuilder.toBytes(),
      'EncryptedPackage': encryptedPackageData,
    };
  }
}

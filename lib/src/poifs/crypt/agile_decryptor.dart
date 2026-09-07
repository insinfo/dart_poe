// Port of org.apache.poi.poifs.crypt.agile.AgileDecryptor
library;

import 'dart:typed_data';

import '../../common/crypto/aes.dart';
import '../../common/crypto/digest.dart';
import 'crypto_functions.dart';
import 'decryptor.dart';

class AgileDecryptor extends Decryptor {
  static final Uint8List _kVerifierInputBlock = Uint8List.fromList([0xfe, 0xa7, 0xd2, 0x76, 0x3b, 0x4b, 0x9e, 0x79]);
  static final Uint8List _kHashedVerifierBlock = Uint8List.fromList([0xd7, 0xaa, 0x0f, 0x6d, 0x30, 0x61, 0x34, 0x4e]);
  static final Uint8List _kCryptoKeyBlock = Uint8List.fromList([0x14, 0x6e, 0x0b, 0xe7, 0xab, 0xac, 0xd0, 0xd6]);

  Uint8List? _secretKey;

  AgileDecryptor(super.encryptionInfo);

  @override
  bool verifyPassword(String password) {
    final ver = encryptionInfo.agileVerifier;
    final header = encryptionInfo.agileHeader;
    if (ver == null || header == null) {
      throw const FormatException('Verifier ou Header Agile ausente.');
    }

    final digestFactory = getDigestFactory(ver.hashAlgorithm);
    final pwHash = hashPassword(
      password,
      digestFactory,
      ver.salt,
      ver.spinCount,
      iteratorFirst: true,
    );

    // 1. Decrypt verifier input
    final verifierInputEnc = _hashInput(
      digestFactory,
      pwHash,
      _kVerifierInputBlock,
      ver.encryptedVerifierHashInput,
      ver.keyBits ~/ 8,
      ver.blockSize,
      ver.salt,
    );
    final verifierHash = (digestFactory()..update(verifierInputEnc)).finish();

    // 2. Decrypt verifier hash
    final verifierHashDec = _hashInput(
      digestFactory,
      pwHash,
      _kHashedVerifierBlock,
      ver.encryptedVerifierHashValue,
      ver.keyBits ~/ 8,
      ver.blockSize,
      ver.salt,
    );
    final trimmedVerifierHashDec = getBlock0(verifierHashDec, ver.hashSize);

    if (listEquals(trimmedVerifierHashDec, verifierHash)) {
      // 3. Decrypt intermediate secret key
      final keyspec = _hashInput(
        digestFactory,
        pwHash,
        _kCryptoKeyBlock,
        ver.encryptedKeyValue,
        ver.keyBits ~/ 8,
        ver.blockSize,
        ver.salt,
      );
      _secretKey = getBlock0(keyspec, header.keyBits ~/ 8);
      return true;
    }
    return false;
  }

  static Uint8List _hashInput(
    Digest Function() digestFactory,
    Uint8List pwHash,
    Uint8List blockKey,
    Uint8List inputKey,
    int keySize,
    int blockSize,
    Uint8List salt,
  ) {
    final intermedKey = generateKey(digestFactory, pwHash, blockKey, keySize);
    final iv = generateIv(digestFactory, salt, null, blockSize);
    final paddedInput = getBlock0(inputKey, getNextBlockSize(inputKey.length, blockSize));
    return AES(intermedKey).decryptCBC(paddedInput, iv);
  }

  @override
  Uint8List decryptPackage(Uint8List encryptedPackageData) {
    if (_secretKey == null) {
      if (!verifyPassword(Decryptor.DEFAULT_PASSWORD)) {
        throw const FormatException('Workbook protegido com senha. Senha incorreta ou ausente.');
      }
    }

    final header = encryptionInfo.agileHeader;
    if (header == null) {
      throw const FormatException('Header Agile ausente.');
    }

    final bd = ByteData.sublistView(encryptedPackageData);
    final streamSize = bd.getUint64(0, Endian.little);

    final keyDataDigestFactory = getDigestFactory(header.hashAlgorithm);
    final out = Uint8List(streamSize);

    var outOffset = 0;
    var inOffset = 8;
    var block = 0;
    final blockKey = Uint8List(4);
    final blockKeyBd = ByteData.sublistView(blockKey);
    final aes = AES(_secretKey!);

    while (outOffset < streamSize && inOffset < encryptedPackageData.length) {
      final remainingEncrypted = encryptedPackageData.length - inOffset;
      final chunkSize = remainingEncrypted >= 4096 ? 4096 : remainingEncrypted;

      blockKeyBd.setUint32(0, block, Endian.little);
      final iv = generateIv(keyDataDigestFactory, header.salt, blockKey, header.blockSize);

      final chunk = encryptedPackageData.sublist(inOffset, inOffset + chunkSize);
      final decrypted = aes.decryptCBC(chunk, iv);

      final toCopy = (streamSize - outOffset < decrypted.length)
          ? (streamSize - outOffset)
          : decrypted.length;
      out.setRange(outOffset, outOffset + toCopy, decrypted);

      outOffset += toCopy;
      inOffset += chunkSize;
      block++;
    }

    return out;
  }
}

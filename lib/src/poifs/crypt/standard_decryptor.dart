// Port of org.apache.poi.poifs.crypt.standard.StandardDecryptor
library;

import 'dart:typed_data';

import '../../common/crypto/aes.dart';
import '../../common/crypto/sha1.dart';
import 'crypto_functions.dart';
import 'decryptor.dart';
import 'encryption_info.dart';

class StandardDecryptor extends Decryptor {
  Uint8List? _secretKey;

  StandardDecryptor(super.encryptionInfo);

  @override
  bool verifyPassword(String password) {
    final ver = encryptionInfo.standardVerifier;
    final header = encryptionInfo.standardHeader;
    if (ver == null || header == null) {
      throw const FormatException('Verifier ou Header padrao ausente.');
    }

    final keySize = header.keySize ~/ 8; // e.g. 16 bytes for AES-128
    final skey = generateSecretKey(password, ver, keySize);
    final aes = AES(skey);

    final verifier = aes.decryptECB(ver.encryptedVerifier);
    final calcVerifierHash = sha1(verifier);

    final decryptedVerifierHash = aes.decryptECB(ver.encryptedVerifierHash);

    if (listEquals(calcVerifierHash, decryptedVerifierHash.sublist(0, calcVerifierHash.length))) {
      _secretKey = skey;
      return true;
    }
    return false;
  }

  static Uint8List generateSecretKey(
    String password,
    StandardEncryptionVerifier ver,
    int keySize,
  ) {
    final pwHash = hashPassword(
      password,
      () => Sha1(),
      ver.salt,
      ver.spinCount,
      iteratorFirst: true,
    );

    final blockKey = Uint8List(4); // 0, 0, 0, 0
    final finalHash = (Sha1()
          ..update(pwHash)
          ..update(blockKey))
        .finish();

    final x1 = _fillAndXor(finalHash, 0x36);
    final x2 = _fillAndXor(finalHash, 0x5c);

    final x3 = Uint8List(x1.length + x2.length);
    x3.setRange(0, x1.length, x1);
    x3.setRange(x1.length, x1.length + x2.length, x2);

    return x3.sublist(0, keySize);
  }

  static Uint8List _fillAndXor(Uint8List hash, int fillByte) {
    final buff = Uint8List(64)..fillRange(0, 64, fillByte);
    for (var i = 0; i < hash.length; i++) {
      buff[i] ^= hash[i];
    }
    return sha1(buff);
  }

  @override
  Uint8List decryptPackage(Uint8List encryptedPackageData) {
    if (_secretKey == null) {
      if (!verifyPassword(Decryptor.DEFAULT_PASSWORD)) {
        throw const FormatException('Workbook protegido com senha. Senha incorreta ou ausente.');
      }
    }

    final bd = ByteData.sublistView(encryptedPackageData);
    final streamSize = bd.getUint64(0, Endian.little);

    final encryptedData = encryptedPackageData.sublist(8);
    final decrypted = AES(_secretKey!).decryptECB(encryptedData);

    return decrypted.sublist(0, streamSize);
  }
}

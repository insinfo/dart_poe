// Port of org.apache.poi.poifs.crypt.CryptoFunctions
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../../common/crypto/digest.dart';
import '../../common/crypto/sha1.dart';
import '../../common/crypto/sha256.dart';
import '../../common/crypto/sha512.dart';

Digest Function() getDigestFactory(String hashAlgorithm) {
  final upper = hashAlgorithm.toUpperCase();
  if (upper.contains('512')) {
    return () => Sha512();
  }
  if (upper.contains('256')) {
    return () => Sha256();
  }
  if (upper.contains('1')) {
    return () => Sha1();
  }
  return () => Sha512();
}

Uint8List getBlock0(Uint8List hash, int size) {
  if (hash.length == size) return hash;
  final result = Uint8List(size);
  final copyLen = math.min(hash.length, size);
  result.setRange(0, copyLen, hash);
  return result;
}

Uint8List getBlock36(Uint8List hash, int size) {
  if (hash.length == size) return hash;
  final result = Uint8List(size)..fillRange(0, size, 0x36);
  final copyLen = math.min(hash.length, size);
  result.setRange(0, copyLen, hash);
  return result;
}

Uint8List getBlockX(Uint8List hash, int size, int fill) {
  if (hash.length == size) return hash;
  final result = Uint8List(size)..fillRange(0, size, fill);
  final copyLen = math.min(hash.length, size);
  result.setRange(0, copyLen, hash);
  return result;
}

int getNextBlockSize(int inputLen, int blockSize) {
  return ((inputLen + blockSize - 1) ~/ blockSize) * blockSize;
}

Uint8List hashPassword(
  String password,
  Digest Function() digestFactory,
  Uint8List salt,
  int spinCount, {
  bool iteratorFirst = true,
}) {
  // UTF-16LE encoding of password
  final pwBytes = Uint8List(password.length * 2);
  final bd = ByteData.sublistView(pwBytes);
  for (var i = 0; i < password.length; i++) {
    bd.setUint16(i * 2, password.codeUnitAt(i), Endian.little);
  }

  final h0 = digestFactory();
  h0.update(salt);
  h0.update(pwBytes);
  var hash = h0.finish();

  final iteratorBytes = Uint8List(4);
  final iterBd = ByteData.sublistView(iteratorBytes);

  for (var i = 0; i < spinCount; i++) {
    iterBd.setUint32(0, i, Endian.little);
    final nextH = digestFactory();
    if (iteratorFirst) {
      nextH.update(iteratorBytes);
      nextH.update(hash);
    } else {
      nextH.update(hash);
      nextH.update(iteratorBytes);
    }
    hash = nextH.finish();
  }
  return hash;
}

Uint8List generateIv(
  Digest Function() digestFactory,
  Uint8List salt,
  Uint8List? blockKey,
  int blockSize,
) {
  Uint8List iv = salt;
  if (blockKey != null) {
    final d = digestFactory();
    d.update(salt);
    d.update(blockKey);
    iv = d.finish();
  }
  return getBlock36(iv, blockSize);
}

/// Cria o verificador de hash XOR de 16 bits para proteção de planilhas e senhas legadas (BIFF8 / OpenXML)
int createXorVerifier1(String password) {
  if (password.isEmpty) return 0;
  final arrByteChars = Uint8List(password.length);
  for (var i = 0; i < password.length; i++) {
    final code = password.codeUnitAt(i);
    final low = code & 0xFF;
    final high = (code >> 8) & 0xFF;
    arrByteChars[i] = low != 0 ? low : high;
  }
  var verifier = 0;
  for (var i = arrByteChars.length - 1; i >= 0; i--) {
    verifier = _rotateLeftBase15Bit(verifier);
    verifier ^= arrByteChars[i];
  }
  verifier = _rotateLeftBase15Bit(verifier);
  verifier ^= arrByteChars.length;
  verifier ^= 0xCE4B;
  return verifier & 0xFFFF;
}

int _rotateLeftBase15Bit(int verifier) {
  final intermediate1 = (verifier & 0x4000) == 0 ? 0 : 1;
  final intermediate2 = (verifier << 1) & 0x7FFF;
  return intermediate1 | intermediate2;
}

Uint8List generateKey(
  Digest Function() digestFactory,
  Uint8List passwordHash,
  Uint8List blockKey,
  int keySize,
) {
  final d = digestFactory();
  d.update(passwordHash);
  d.update(blockKey);
  final key = d.finish();
  return getBlock36(key, keySize);
}

bool listEquals(Uint8List a, Uint8List b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

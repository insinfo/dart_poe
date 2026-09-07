// Pure Dart HMAC (RFC 2104)
library;

import 'dart:typed_data';

import 'digest.dart';
import 'sha1.dart';
import 'sha256.dart';
import 'sha512.dart';

class Hmac {
  final Digest Function() _digestFactory;
  final Uint8List _key;

  Hmac(this._digestFactory, List<int> key) : _key = Uint8List.fromList(key);

  Uint8List process(List<int> data) {
    final d = _digestFactory();
    final blockLen = d.blockLength;

    Uint8List k;
    if (_key.length > blockLen) {
      k = Uint8List.fromList((_digestFactory()..update(_key)).finish());
    } else {
      k = _key;
    }

    final kPad = Uint8List(blockLen);
    kPad.setRange(0, k.length, k);

    final ipad = Uint8List(blockLen);
    final opad = Uint8List(blockLen);
    for (var i = 0; i < blockLen; i++) {
      ipad[i] = kPad[i] ^ 0x36;
      opad[i] = kPad[i] ^ 0x5C;
    }

    final innerDigest = (_digestFactory()
          ..update(ipad)
          ..update(data))
        .finish();

    return (_digestFactory()
          ..update(opad)
          ..update(innerDigest))
        .finish();
  }
}

Uint8List hmacSha1(List<int> key, List<int> data) =>
    Hmac(() => Sha1(), key).process(data);

Uint8List hmacSha256(List<int> key, List<int> data) =>
    Hmac(() => Sha256(), key).process(data);

Uint8List hmacSha512(List<int> key, List<int> data) =>
    Hmac(() => Sha512(), key).process(data);

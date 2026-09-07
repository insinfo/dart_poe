// Pure Dart SHA-1 (FIPS 180-4)
library;

import 'dart:typed_data';

import 'digest.dart';

class Sha1 extends BlockDigest {
  Sha1() : super(64) {
    resetState();
  }

  final Uint32List _h = Uint32List(5);
  final Uint32List _w = Uint32List(80);

  @override
  int get digestLength => 20;

  @override
  void resetState() {
    _h[0] = 0x67452301;
    _h[1] = 0xEFCDAB89;
    _h[2] = 0x98BADCFE;
    _h[3] = 0x10325476;
    _h[4] = 0xC3D2E1F0;
  }

  static int _rotl(int x, int n) =>
      ((x << n) | (x >>> (32 - n))) & 0xFFFFFFFF;

  @override
  void processBlock(Uint8List d, int off) {
    final w = _w;
    for (var i = 0; i < 16; i++) {
      final j = off + i * 4;
      w[i] = (d[j] << 24) | (d[j + 1] << 16) | (d[j + 2] << 8) | d[j + 3];
    }
    for (var i = 16; i < 80; i++) {
      w[i] = _rotl(w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16], 1);
    }

    var a = _h[0], b = _h[1], c = _h[2], dd = _h[3], e = _h[4];

    for (var i = 0; i < 80; i++) {
      final int f, k;
      if (i < 20) {
        f = (b & c) | (~b & dd);
        k = 0x5A827999;
      } else if (i < 40) {
        f = b ^ c ^ dd;
        k = 0x6ED9EBA1;
      } else if (i < 60) {
        f = (b & c) | (b & dd) | (c & dd);
        k = 0x8F1BBCDC;
      } else {
        f = b ^ c ^ dd;
        k = 0xCA62C1D6;
      }
      final tmp = (_rotl(a, 5) + (f & 0xFFFFFFFF) + e + k + w[i]) & 0xFFFFFFFF;
      e = dd;
      dd = c;
      c = _rotl(b, 30);
      b = a;
      a = tmp;
    }

    _h[0] = (_h[0] + a) & 0xFFFFFFFF;
    _h[1] = (_h[1] + b) & 0xFFFFFFFF;
    _h[2] = (_h[2] + c) & 0xFFFFFFFF;
    _h[3] = (_h[3] + dd) & 0xFFFFFFFF;
    _h[4] = (_h[4] + e) & 0xFFFFFFFF;
  }

  @override
  void writeState(Uint8List out) {
    for (var i = 0; i < 5; i++) {
      final v = _h[i];
      out[i * 4] = (v >>> 24) & 0xFF;
      out[i * 4 + 1] = (v >>> 16) & 0xFF;
      out[i * 4 + 2] = (v >>> 8) & 0xFF;
      out[i * 4 + 3] = v & 0xFF;
    }
  }
}

Uint8List sha1(List<int> data) => (Sha1()..update(data)).finish();

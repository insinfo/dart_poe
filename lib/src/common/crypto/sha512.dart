// Pure Dart SHA-512 (FIPS 180-4) using 32-bit word pairs
library;

import 'dart:typed_data';

import 'digest.dart';

final Uint32List _kh = Uint32List.fromList(const <int>[
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
  0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
  0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
  0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
  0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
  0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
  0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
  0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
  0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  0xca273ece, 0xd186b8c7, 0xeada7dd6, 0xf57d4f7f,
  0x06f067aa, 0x0a637dc5, 0x113f9804, 0x1b710b35,
  0x28db77f5, 0x32caab7b, 0x3c9ebe0a, 0x431d67c4,
  0x4cc5d4be, 0x597f299c, 0x5fcb6fab, 0x6c44198c,
]);

final Uint32List _kl = Uint32List.fromList(const <int>[
  0xd728ae22, 0x23ef65cd, 0xec4d3b2f, 0x8189dbbc,
  0xf348b538, 0xb605d019, 0xaf194f9b, 0xda6d8118,
  0xa3030242, 0x45706fbe, 0x4ee4b28c, 0xd5ffb4e2,
  0xf27b896f, 0x3b1696b1, 0x25c71235, 0xcf692694,
  0x9ef14ad2, 0x384f25e3, 0x8b8cd5b5, 0x77ac9c65,
  0x592b0275, 0x6ea6e483, 0xbd41fbd4, 0x831153b5,
  0xee66dfab, 0x2db43210, 0x98fb213f, 0xbeef0ee4,
  0x3da88fc2, 0x930aa725, 0xe003826f, 0x0a0e6e70,
  0x46d22ffc, 0x5c26c926, 0x5ac42aed, 0x9d95b3df,
  0x8baf63de, 0x3c77b2a8, 0x47edaee6, 0x1482353b,
  0x4cf10364, 0xbc423001, 0xd0f89791, 0x0654be30,
  0xd6ef5218, 0x5565a910, 0x5771202a, 0x32bbd1b8,
  0xb8d2d0c8, 0x5141ab53, 0xdf8eeb99, 0xe19b48a8,
  0xc5c95a63, 0xe3418acb, 0x7763e373, 0xd6b2b8a3,
  0x5defb2fc, 0x43172f60, 0xa1f0ab72, 0x1a6439ec,
  0x23631e28, 0xde82bde9, 0xb2c67915, 0xe372532b,
  0xea26619c, 0x21c0c207, 0xcde0eb1e, 0xee6ed178,
  0x72176fba, 0xa2c898a6, 0xbef90dae, 0x131c471b,
  0x23047d84, 0x40c72493, 0x15c9bebc, 0x9c100d4c,
  0xcb3e42b6, 0xfc657e2a, 0x3ad6faec, 0x4a475817,
]);

class Sha512 extends BlockDigest {
  Sha512() : super(128) {
    resetState();
  }

  final Uint32List _hh = Uint32List(8);
  final Uint32List _hl = Uint32List(8);
  final Uint32List _wh = Uint32List(80);
  final Uint32List _wl = Uint32List(80);

  @override
  int get digestLength => 64;

  @override
  void resetState() {
    _hh[0] = 0x6a09e667; _hl[0] = 0xf3bcc908;
    _hh[1] = 0xbb67ae85; _hl[1] = 0x84caa73b;
    _hh[2] = 0x3c6ef372; _hl[2] = 0xfe94f82b;
    _hh[3] = 0xa54ff53a; _hl[3] = 0x5f1d36f1;
    _hh[4] = 0x510e527f; _hl[4] = 0xade682d1;
    _hh[5] = 0x9b05688c; _hl[5] = 0x2b3e6c1f;
    _hh[6] = 0x1f83d9ab; _hl[6] = 0xfb41bd6b;
    _hh[7] = 0x5be0cd19; _hl[7] = 0x137e2179;
  }

  static int _rotrH(int h, int l, int n) {
    if (n < 32) return ((h >>> n) | (l << (32 - n))) & 0xFFFFFFFF;
    if (n == 32) return l;
    final m = n - 32;
    return ((l >>> m) | (h << (32 - m))) & 0xFFFFFFFF;
  }

  static int _rotrL(int h, int l, int n) {
    if (n < 32) return ((l >>> n) | (h << (32 - n))) & 0xFFFFFFFF;
    if (n == 32) return h;
    final m = n - 32;
    return ((h >>> m) | (l << (32 - m))) & 0xFFFFFFFF;
  }

  static int _shrH(int h, int l, int n) {
    if (n < 32) return (h >>> n) & 0xFFFFFFFF;
    return 0;
  }

  static int _shrL(int h, int l, int n) {
    if (n < 32) return ((l >>> n) | (h << (32 - n))) & 0xFFFFFFFF;
    if (n == 32) return h;
    return (h >>> (n - 32)) & 0xFFFFFFFF;
  }

  @override
  void processBlock(Uint8List d, int off) {
    final wh = _wh;
    final wl = _wl;
    final bd = ByteData.sublistView(d, off, off + 128);

    for (var i = 0; i < 16; i++) {
      wh[i] = bd.getUint32(i * 8, Endian.big);
      wl[i] = bd.getUint32(i * 8 + 4, Endian.big);
    }

    for (var i = 16; i < 80; i++) {
      final xh = wh[i - 15], xl = wl[i - 15];
      final s0h = _rotrH(xh, xl, 1) ^ _rotrH(xh, xl, 8) ^ _shrH(xh, xl, 7);
      final s0l = _rotrL(xh, xl, 1) ^ _rotrL(xh, xl, 8) ^ _shrL(xh, xl, 7);

      final yh = wh[i - 2], yl = wl[i - 2];
      final s1h = _rotrH(yh, yl, 19) ^ _rotrH(yh, yl, 61) ^ _shrH(yh, yl, 6);
      final s1l = _rotrL(yh, yl, 19) ^ _rotrL(yh, yl, 61) ^ _shrL(yh, yl, 6);

      final sumL = wl[i - 16] + s0l + wl[i - 7] + s1l;
      final carry = sumL ~/ 0x100000000;
      wl[i] = sumL & 0xFFFFFFFF;
      wh[i] = (wh[i - 16] + s0h + wh[i - 7] + s1h + carry) & 0xFFFFFFFF;
    }

    var ah = _hh[0], al = _hl[0];
    var bh = _hh[1], bl = _hl[1];
    var ch = _hh[2], cl = _hl[2];
    var dh = _hh[3], dl = _hl[3];
    var eh = _hh[4], el = _hl[4];
    var fh = _hh[5], fl = _hl[5];
    var gh = _hh[6], gl = _hl[6];
    var hh = _hh[7], hl = _hl[7];

    for (var i = 0; i < 80; i++) {
      final s1h = _rotrH(eh, el, 14) ^ _rotrH(eh, el, 18) ^ _rotrH(eh, el, 41);
      final s1l = _rotrL(eh, el, 14) ^ _rotrL(eh, el, 18) ^ _rotrL(eh, el, 41);

      final chh = (eh & fh) ^ (~eh & gh);
      final chl = (el & fl) ^ (~el & gl);

      final t1l = hl + s1l + chl + _kl[i] + wl[i];
      final carry1 = t1l ~/ 0x100000000;
      final t1h = (hh + s1h + chh + _kh[i] + wh[i] + carry1) & 0xFFFFFFFF;

      final s0h = _rotrH(ah, al, 28) ^ _rotrH(ah, al, 34) ^ _rotrH(ah, al, 39);
      final s0l = _rotrL(ah, al, 28) ^ _rotrL(ah, al, 34) ^ _rotrL(ah, al, 39);

      final majh = (ah & bh) ^ (ah & ch) ^ (bh & ch);
      final majl = (al & bl) ^ (al & cl) ^ (bl & cl);

      final t2l = s0l + majl;
      final carry2 = t2l ~/ 0x100000000;
      final t2h = (s0h + majh + carry2) & 0xFFFFFFFF;

      hh = gh; hl = gl;
      gh = fh; gl = fl;
      fh = eh; fl = el;

      final sumEl = dl + (t1l & 0xFFFFFFFF);
      eh = (dh + t1h + (sumEl ~/ 0x100000000)) & 0xFFFFFFFF;
      el = sumEl & 0xFFFFFFFF;

      dh = ch; dl = cl;
      ch = bh; cl = bl;
      bh = ah; bl = al;

      final sumAl = (t1l & 0xFFFFFFFF) + (t2l & 0xFFFFFFFF);
      ah = (t1h + t2h + (sumAl ~/ 0x100000000)) & 0xFFFFFFFF;
      al = sumAl & 0xFFFFFFFF;
    }

    final sum0l = _hl[0] + al;
    _hh[0] = (_hh[0] + ah + (sum0l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[0] = sum0l & 0xFFFFFFFF;

    final sum1l = _hl[1] + bl;
    _hh[1] = (_hh[1] + bh + (sum1l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[1] = sum1l & 0xFFFFFFFF;

    final sum2l = _hl[2] + cl;
    _hh[2] = (_hh[2] + ch + (sum2l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[2] = sum2l & 0xFFFFFFFF;

    final sum3l = _hl[3] + dl;
    _hh[3] = (_hh[3] + dh + (sum3l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[3] = sum3l & 0xFFFFFFFF;

    final sum4l = _hl[4] + el;
    _hh[4] = (_hh[4] + eh + (sum4l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[4] = sum4l & 0xFFFFFFFF;

    final sum5l = _hl[5] + fl;
    _hh[5] = (_hh[5] + fh + (sum5l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[5] = sum5l & 0xFFFFFFFF;

    final sum6l = _hl[6] + gl;
    _hh[6] = (_hh[6] + gh + (sum6l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[6] = sum6l & 0xFFFFFFFF;

    final sum7l = _hl[7] + hl;
    _hh[7] = (_hh[7] + hh + (sum7l ~/ 0x100000000)) & 0xFFFFFFFF;
    _hl[7] = sum7l & 0xFFFFFFFF;
  }

  @override
  void writeState(Uint8List out) {
    final bd = ByteData.sublistView(out);
    for (var i = 0; i < 8; i++) {
      bd.setUint32(i * 8, _hh[i], Endian.big);
      bd.setUint32(i * 8 + 4, _hl[i], Endian.big);
    }
  }
}

Uint8List sha512(List<int> data) => (Sha512()..update(data)).finish();

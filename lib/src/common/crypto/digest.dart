// Pure Dart Digest abstraction
library;

import 'dart:typed_data';

abstract class Digest {
  int get digestLength;
  int get blockLength;

  void update(List<int> data, [int offset = 0, int? length]);
  void updateByte(int b);
  Uint8List finish();
  void reset();
}

abstract class BlockDigest implements Digest {
  final Uint8List _block;
  int _blockLen = 0;
  int _totalBytes = 0;

  BlockDigest(int blockLength) : _block = Uint8List(blockLength);

  @override
  int get blockLength => _block.length;

  void processBlock(Uint8List data, int offset);
  void writeState(Uint8List out);
  void resetState();

  @override
  void reset() {
    _blockLen = 0;
    _totalBytes = 0;
    resetState();
  }

  @override
  void updateByte(int b) {
    _block[_blockLen++] = b;
    _totalBytes++;
    if (_blockLen == _block.length) {
      processBlock(_block, 0);
      _blockLen = 0;
    }
  }

  @override
  void update(List<int> data, [int offset = 0, int? length]) {
    final len = length ?? (data.length - offset);
    var off = offset;
    var remaining = len;

    if (_blockLen > 0) {
      final needed = _block.length - _blockLen;
      if (remaining >= needed) {
        for (var i = 0; i < needed; i++) {
          _block[_blockLen + i] = data[off + i];
        }
        _totalBytes += needed;
        processBlock(_block, 0);
        _blockLen = 0;
        off += needed;
        remaining -= needed;
      } else {
        for (var i = 0; i < remaining; i++) {
          _block[_blockLen + i] = data[off + i];
        }
        _blockLen += remaining;
        _totalBytes += remaining;
        return;
      }
    }

    final uint8 = data is Uint8List ? data : Uint8List.fromList(data);
    while (remaining >= _block.length) {
      processBlock(uint8, off);
      _totalBytes += _block.length;
      off += _block.length;
      remaining -= _block.length;
    }

    if (remaining > 0) {
      for (var i = 0; i < remaining; i++) {
        _block[i] = uint8[off + i];
      }
      _blockLen = remaining;
      _totalBytes += remaining;
    }
  }

  @override
  Uint8List finish() {
    final bitLength = _totalBytes * 8;
    updateByte(0x80);

    final padTarget = _block.length - (_block.length >= 128 ? 16 : 8);
    if (_blockLen > padTarget) {
      while (_blockLen != 0) {
        updateByte(0x00);
      }
    }
    while (_blockLen < padTarget) {
      updateByte(0x00);
    }

    if (_block.length >= 128) {
      for (var i = 0; i < 8; i++) {
        updateByte(0x00);
      }
      for (var i = 7; i >= 0; i--) {
        updateByte((bitLength >>> (i * 8)) & 0xFF);
      }
    } else {
      for (var i = 7; i >= 0; i--) {
        updateByte((bitLength >>> (i * 8)) & 0xFF);
      }
    }

    final out = Uint8List(digestLength);
    writeState(out);
    reset();
    return out;
  }
}

// Port of org.apache.poi.util.LittleEndianInput
library;

import 'dart:typed_data';
import 'little_endian.dart';

abstract class LittleEndianInput {
  int readByte();
  int readUByte();
  int readShort();
  int readUShort();
  int readInt();
  int readLong();
  double readDouble();
  void readFully(Uint8List buffer, [int off = 0, int? len]);
  void readPlain(Uint8List buffer, [int off = 0, int? len]);
  int get available;
  int? peekUShort() => null;
}

class LittleEndianByteArrayInputStream implements LittleEndianInput {
  final Uint8List _buf;
  int _readIndex;
  final int _endIndex;

  LittleEndianByteArrayInputStream(this._buf, [int offset = 0, int? length])
      : _readIndex = offset,
        _endIndex = length == null ? _buf.length : offset + length;

  int get readIndex => _readIndex;

  @override
  int? peekUShort() {
    if (available < 2) return null;
    return LittleEndian.getUShort(_buf, _readIndex);
  }

  @override
  int get available => _endIndex - _readIndex;

  void _checkAvailable(int needed) {
    if (needed > available) {
      throw IndexError.withLength(needed, available, message: 'Buffer underflow');
    }
  }

  @override
  int readByte() {
    _checkAvailable(1);
    return LittleEndian.getByte(_buf, _readIndex++);
  }

  @override
  int readUByte() {
    _checkAvailable(1);
    return LittleEndian.getUByte(_buf, _readIndex++);
  }

  @override
  int readShort() {
    _checkAvailable(2);
    final res = LittleEndian.getShort(_buf, _readIndex);
    _readIndex += 2;
    return res;
  }

  @override
  int readUShort() {
    _checkAvailable(2);
    final res = LittleEndian.getUShort(_buf, _readIndex);
    _readIndex += 2;
    return res;
  }

  @override
  int readInt() {
    _checkAvailable(4);
    final res = LittleEndian.getInt(_buf, _readIndex);
    _readIndex += 4;
    return res;
  }

  @override
  int readLong() {
    _checkAvailable(8);
    final res = LittleEndian.getLong(_buf, _readIndex);
    _readIndex += 8;
    return res;
  }

  @override
  double readDouble() {
    _checkAvailable(8);
    final res = LittleEndian.getDouble(_buf, _readIndex);
    _readIndex += 8;
    return res;
  }

  @override
  void readFully(Uint8List buffer, [int off = 0, int? len]) {
    final l = len ?? buffer.length;
    _checkAvailable(l);
    buffer.setRange(off, off + l, _buf, _readIndex);
    _readIndex += l;
  }

  @override
  void readPlain(Uint8List buffer, [int off = 0, int? len]) {
    readFully(buffer, off, len);
  }
}

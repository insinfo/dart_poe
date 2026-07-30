// Port of org.apache.poi.util.LittleEndianOutput
library;

import 'dart:typed_data';
import 'little_endian.dart';

abstract class LittleEndianOutput {
  void writeByte(int v);
  void writeShort(int v);
  void writeInt(int v);
  void writeLong(int v);
  void writeDouble(double v);
  void write(List<int> b, [int off = 0, int? len]);
}

class LittleEndianByteArrayOutputStream implements LittleEndianOutput {
  final Uint8List _buf;
  int _writeIndex;

  LittleEndianByteArrayOutputStream(this._buf, [int offset = 0])
      : _writeIndex = offset;

  int get writeIndex => _writeIndex;

  void _checkAvailable(int needed) {
    if (_writeIndex + needed > _buf.length) {
      throw IndexError.withLength(needed, _buf.length - _writeIndex, message: 'Buffer overflow');
    }
  }

  @override
  void writeByte(int v) {
    _checkAvailable(1);
    _buf[_writeIndex++] = v & 0xff;
  }

  @override
  void writeShort(int v) {
    _checkAvailable(2);
    LittleEndian.putShort(_buf, _writeIndex, v);
    _writeIndex += 2;
  }

  @override
  void writeInt(int v) {
    _checkAvailable(4);
    LittleEndian.putInt(_buf, _writeIndex, v);
    _writeIndex += 4;
  }

  @override
  void writeLong(int v) {
    _checkAvailable(8);
    LittleEndian.putLong(_buf, _writeIndex, v);
    _writeIndex += 8;
  }

  @override
  void writeDouble(double v) {
    _checkAvailable(8);
    LittleEndian.putDouble(_buf, _writeIndex, v);
    _writeIndex += 8;
  }

  @override
  void write(List<int> b, [int off = 0, int? len]) {
    final l = len ?? (b.length - off);
    _checkAvailable(l);
    _buf.setRange(_writeIndex, _writeIndex + l, b.sublist(off, off + l));
    _writeIndex += l;
  }
}

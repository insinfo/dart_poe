// Port of org.apache.poi.hssf.record.RecordInputStream
library;

import 'dart:typed_data';

import '../../common/io/little_endian_input.dart';

class RecordInputStream implements LittleEndianInput {
  final LittleEndianInput _in;
  int _currentSid = -1;
  int _currentDataSize = 0;
  int _currentDataOffset = 0;

  RecordInputStream(this._in);

  factory RecordInputStream.fromBytes(Uint8List bytes) {
    return RecordInputStream(LittleEndianByteArrayInputStream(bytes));
  }

  int get sid => _currentSid;

  /// Verifica se há um próximo registro na stream BIFF.
  bool hasNextRecord() {
    return _in.available >= 4;
  }

  /// Avança para o próximo registro BIFF. Retorna o [sid] do registro.
  int nextRecord() {
    if (!hasNextRecord()) {
      _currentSid = -1;
      _currentDataSize = 0;
      _currentDataOffset = 0;
      return -1;
    }
    _currentSid = _in.readUShort();
    _currentDataSize = _in.readUShort();
    _currentDataOffset = 0;
    return _currentSid;
  }

  @override
  int get available => _currentDataSize - _currentDataOffset;

  static const int continueRecordSid = 0x003C;

  @override
  int? peekUShort() => _in.peekUShort();

  bool get _isContinueNext => _in.peekUShort() == continueRecordSid;

  void _checkAvailable(int needed) {
    if (needed > available) {
      if (available == 0 && _isContinueNext) {
        _in.readUShort(); // consome o sid 0x003C do ContinueRecord
        _currentDataSize = _in.readUShort();
        _currentDataOffset = 0;
        if (needed <= available) return;
      }
      throw IndexError.withLength(needed, available, message: 'Fim de registro BIFF atingido');
    }
  }

  @override
  int readByte() {
    _checkAvailable(1);
    _currentDataOffset += 1;
    return _in.readByte();
  }

  @override
  int readUByte() {
    _checkAvailable(1);
    _currentDataOffset += 1;
    return _in.readUByte();
  }

  @override
  int readShort() {
    _checkAvailable(2);
    _currentDataOffset += 2;
    return _in.readShort();
  }

  @override
  int readUShort() {
    _checkAvailable(2);
    _currentDataOffset += 2;
    return _in.readUShort();
  }

  @override
  int readInt() {
    _checkAvailable(4);
    _currentDataOffset += 4;
    return _in.readInt();
  }

  @override
  int readLong() {
    _checkAvailable(8);
    _currentDataOffset += 8;
    return _in.readLong();
  }

  @override
  double readDouble() {
    _checkAvailable(8);
    _currentDataOffset += 8;
    return _in.readDouble();
  }

  @override
  void readFully(Uint8List buffer, [int off = 0, int? len]) {
    var l = len ?? buffer.length;
    var currentOff = off;
    while (l > 0) {
      if (available == 0) {
        if (_isContinueNext) {
          _in.readUShort();
          _currentDataSize = _in.readUShort();
          _currentDataOffset = 0;
        } else {
          throw IndexError.withLength(l, available, message: 'Fim de registro BIFF atingido');
        }
      }
      final toRead = l < available ? l : available;
      _in.readFully(buffer, currentOff, toRead);
      _currentDataOffset += toRead;
      currentOff += toRead;
      l -= toRead;
    }
  }

  @override
  void readPlain(Uint8List buffer, [int off = 0, int? len]) {
    readFully(buffer, off, len);
  }

  /// Lê o payload completo do registro atual como um array de bytes,
  /// encadeando automaticamente blocos ContinueRecord subsequentes se houver.
  Uint8List readRemainder() {
    final chunks = <Uint8List>[];
    var totalLen = 0;
    while (true) {
      final rem = available;
      if (rem > 0) {
        final buf = Uint8List(rem);
        readFully(buf);
        chunks.add(buf);
        totalLen += rem;
      }
      if (available == 0 && _isContinueNext) {
        _in.readUShort();
        _currentDataSize = _in.readUShort();
        _currentDataOffset = 0;
      } else {
        break;
      }
    }
    if (chunks.length == 1) return chunks[0];
    final result = Uint8List(totalLen);
    var offset = 0;
    for (final c in chunks) {
      result.setRange(offset, offset + c.length, c);
      offset += c.length;
    }
    return result;
  }
}

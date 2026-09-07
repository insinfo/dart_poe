// Port of org.apache.poi.poifs.filesystem.DocumentInputStream
library;

import 'dart:typed_data';

import '../../common/io/little_endian_input.dart';
import '../property/property.dart';

class DocumentInputStream implements LittleEndianInput {
  final DocumentProperty document;
  final Uint8List _data;
  final LittleEndianByteArrayInputStream _stream;

  DocumentInputStream(this.document, this._data)
      : _stream = LittleEndianByteArrayInputStream(_data);

  Uint8List get data => _data;

  @override
  int get available => _stream.available;

  @override
  int readByte() => _stream.readByte();

  @override
  int readUByte() => _stream.readUByte();

  @override
  int readShort() => _stream.readShort();

  @override
  int readUShort() => _stream.readUShort();

  @override
  int readInt() => _stream.readInt();

  @override
  int readLong() => _stream.readLong();

  @override
  double readDouble() => _stream.readDouble();

  @override
  void readFully(Uint8List buffer, [int off = 0, int? len]) {
    _stream.readFully(buffer, off, len);
  }

  @override
  void readPlain(Uint8List buffer, [int off = 0, int? len]) {
    _stream.readPlain(buffer, off, len);
  }

  @override
  int? peekUShort() => _stream.peekUShort();
}

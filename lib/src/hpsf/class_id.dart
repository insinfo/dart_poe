// Port of org.apache.poi.hpsf.ClassID
library;

import 'dart:typed_data';

import '../common/io/little_endian_input.dart';
import '../common/io/little_endian_output.dart';

class ClassID {
  static const int length = 16;
  final Uint8List _bytes = Uint8List(16);

  ClassID([Uint8List? initial]) {
    if (initial != null) {
      _bytes.setRange(0, 16, initial);
    }
  }

  factory ClassID.read(LittleEndianInput input) {
    final raw = Uint8List(16);
    input.readFully(raw);
    final cid = ClassID();
    cid.read(raw, 0);
    return cid;
  }

  factory ClassID.parse(String externalForm) {
    final clsStr = externalForm.replaceAll(RegExp(r'[{}-]'), '');
    final bytes = Uint8List(16);
    for (var i = 0; i < clsStr.length; i += 2) {
      bytes[i ~/ 2] = int.parse(clsStr.substring(i, i + 2), radix: 16);
    }
    final cid = ClassID();
    cid._bytes.setRange(0, 16, bytes);
    return cid;
  }

  void read(Uint8List src, int offset) {
    // Data1 (4 bytes LE to BE)
    _bytes[0] = src[3 + offset];
    _bytes[1] = src[2 + offset];
    _bytes[2] = src[1 + offset];
    _bytes[3] = src[0 + offset];
    // Data2 (2 bytes LE to BE)
    _bytes[4] = src[5 + offset];
    _bytes[5] = src[4 + offset];
    // Data3 (2 bytes LE to BE)
    _bytes[6] = src[7 + offset];
    _bytes[7] = src[6 + offset];
    // Data4 (8 bytes as-is)
    for (var i = 0; i < 8; i++) {
      _bytes[8 + i] = src[8 + offset + i];
    }
  }

  void write(LittleEndianOutput out) {
    final dst = Uint8List(16);
    // Data1
    dst[0] = _bytes[3];
    dst[1] = _bytes[2];
    dst[2] = _bytes[1];
    dst[3] = _bytes[0];
    // Data2
    dst[4] = _bytes[5];
    dst[5] = _bytes[4];
    // Data3
    dst[6] = _bytes[7];
    dst[7] = _bytes[6];
    // Data4
    for (var i = 0; i < 8; i++) {
      dst[8 + i] = _bytes[8 + i];
    }
    out.write(dst);
  }

  Uint8List get bytes => Uint8List.fromList(_bytes);

  static final ClassID stdMoniker =
      ClassID.parse('{79EAC9D0-BAF9-11CE-8C82-00AA004BA90B}');
  static final ClassID urlMoniker =
      ClassID.parse('{79EAC9E0-BAF9-11CE-8C82-00AA004BA90B}');
  static final ClassID fileMoniker =
      ClassID.parse('{00000303-0000-0000-C000-000000000046}');
  static final ClassID summaryInformation =
      ClassID.parse('{F29F85E0-4FF9-1068-AB91-08002B27B3D9}');
  static final ClassID documentSummaryInformation =
      ClassID.parse('{D5CDD502-2E9C-101B-9397-08002B2CF9AE}');

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ClassID) return false;
    for (var i = 0; i < 16; i++) {
      if (_bytes[i] != other._bytes[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode {
    var h = 0;
    for (final b in _bytes) {
      h = (h * 31 + b) & 0x7FFFFFFF;
    }
    return h;
  }
}

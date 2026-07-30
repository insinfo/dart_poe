// Port of org.apache.poi.poifs.storage.BATBlock
library;

import 'dart:typed_data';

import '../../common/io/little_endian.dart';

class BATConstants {
  BATConstants._();
  static const int unused = -1; // 0xFFFFFFFF
  static const int endOfChain = -2; // 0xFFFFFFFE
  static const int fatSector = -3; // 0xFFFFFFFD
  static const int difatSector = -4; // 0xFFFFFFFC
}

class BATBlock {
  final List<int> values;

  BATBlock(this.values);

  factory BATBlock.parse(Uint8List sectorData) {
    final count = sectorData.length ~/ 4;
    final values = <int>[];
    for (var i = 0; i < count; i++) {
      values.add(LittleEndian.getInt(sectorData, i * 4));
    }
    return BATBlock(values);
  }

  Uint8List toBytes(int sectorSize) {
    final data = Uint8List(sectorSize);
    final count = sectorSize ~/ 4;
    for (var i = 0; i < count; i++) {
      final v = i < values.length ? values[i] : BATConstants.unused;
      LittleEndian.putInt(data, i * 4, v);
    }
    return data;
  }
}

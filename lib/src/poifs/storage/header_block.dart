// Port of org.apache.poi.poifs.storage.HeaderBlock
library;

import 'dart:typed_data';

import '../../common/io/little_endian.dart';

class HeaderBlockConstants {
  HeaderBlockConstants._();
  static const int headerSize = 512;
  static const List<int> magicBytes = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
}

class HeaderBlock {
  final int bigBlockSize; // 512 ou 4096
  final int bATCount;
  final int propertyStart;
  final int sbatStart;
  final int sbatCount;
  final int xbatStart;
  final int xbatCount;
  final List<int> bATArray;

  HeaderBlock({
    required this.bigBlockSize,
    required this.bATCount,
    required this.propertyStart,
    required this.sbatStart,
    required this.sbatCount,
    required this.xbatStart,
    required this.xbatCount,
    required this.bATArray,
  });

  factory HeaderBlock.parse(Uint8List headerData) {
    if (headerData.length < HeaderBlockConstants.headerSize) {
      throw const FormatException('HeaderBlock muito pequeno (esperado 512 bytes).');
    }

    // Validar assinatura magic OLE2
    for (var i = 0; i < 8; i++) {
      if (headerData[i] != HeaderBlockConstants.magicBytes[i]) {
        throw const FormatException('Formato OLE2/POIFS invalido (magic signature incorreta).');
      }
    }

    final sectorShift = LittleEndian.getShort(headerData, 30);
    final bigBlockSize = 1 << sectorShift;

    final bATCount = LittleEndian.getInt(headerData, 44);
    final propertyStart = LittleEndian.getInt(headerData, 48);
    final sbatStart = LittleEndian.getInt(headerData, 60);
    final sbatCount = LittleEndian.getInt(headerData, 64);
    final xbatStart = LittleEndian.getInt(headerData, 68);
    final xbatCount = LittleEndian.getInt(headerData, 72);

    final bATArray = <int>[];
    var offset = 76;
    for (var i = 0; i < 109; i++) {
      bATArray.add(LittleEndian.getInt(headerData, offset));
      offset += 4;
    }

    return HeaderBlock(
      bigBlockSize: bigBlockSize,
      bATCount: bATCount,
      propertyStart: propertyStart,
      sbatStart: sbatStart,
      sbatCount: sbatCount,
      xbatStart: xbatStart,
      xbatCount: xbatCount,
      bATArray: bATArray,
    );
  }

  Uint8List toBytes() {
    final data = Uint8List(HeaderBlockConstants.headerSize);
    data.setRange(0, 8, HeaderBlockConstants.magicBytes);
    // CLSID zeros
    LittleEndian.putShort(data, 24, 0x003e); // minor version
    LittleEndian.putShort(data, 26, 0x0003); // major version 3 (512 bytes)
    LittleEndian.putShort(data, 28, -2); // byte order FE FF
    LittleEndian.putShort(data, 30, 9); // 2^9 = 512
    LittleEndian.putShort(data, 32, 6); // 2^6 = 64 (mini sector)
    LittleEndian.putInt(data, 44, bATCount);
    LittleEndian.putInt(data, 48, propertyStart);
    LittleEndian.putInt(data, 60, sbatStart);
    LittleEndian.putInt(data, 64, sbatCount);
    LittleEndian.putInt(data, 68, xbatStart);
    LittleEndian.putInt(data, 72, xbatCount);

    var offset = 76;
    for (var i = 0; i < 109; i++) {
      final val = i < bATArray.length ? bATArray[i] : -1; // FAT_SECTOR_END_CHAIN / UNUSED
      LittleEndian.putInt(data, offset, val);
      offset += 4;
    }
    return data;
  }
}

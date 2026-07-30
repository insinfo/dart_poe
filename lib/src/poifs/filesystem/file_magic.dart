// Port of org.apache.poi.poifs.filesystem.FileMagic
library;

import 'dart:typed_data';

enum FileMagic {
  ole2,
  ooxml,
  xml,
  unknown;

  static FileMagic valueOf(Uint8List magic) {
    if (magic.length >= 8 &&
        magic[0] == 0xD0 &&
        magic[1] == 0xCF &&
        magic[2] == 0x11 &&
        magic[3] == 0xE0 &&
        magic[4] == 0xA1 &&
        magic[5] == 0xB1 &&
        magic[6] == 0x1A &&
        magic[7] == 0xE1) {
      return FileMagic.ole2;
    }
    if (magic.length >= 4 &&
        magic[0] == 0x50 &&
        magic[1] == 0x4B &&
        magic[2] == 0x03 &&
        magic[3] == 0x04) {
      return FileMagic.ooxml;
    }
    if (magic.length >= 5 &&
        magic[0] == 0x3C &&
        magic[1] == 0x3F &&
        magic[2] == 0x78 &&
        magic[3] == 0x6D) {
      return FileMagic.xml;
    }
    return FileMagic.unknown;
  }
}

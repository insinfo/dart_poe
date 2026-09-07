// Port of org.apache.poi.xssf.binary.XSSFBParser
library;

import 'dart:typed_data';
import '../../common/io/little_endian_input.dart';

abstract class XSSFBParser {
  final LittleEndianInput isInput;
  final Set<int>? recordFilter;

  XSSFBParser(this.isInput, [this.recordFilter]);

  void parse() {
    while (isInput.available > 0) {
      final b1 = isInput.readUByte();
      int recordId;
      if ((b1 & 0x80) != 0) {
        final b2 = isInput.readUByte();
        recordId = ((b2 & 0x7F) << 7) | (b1 & 0x7F);
      } else {
        recordId = b1;
      }

      var recordLength = 0;
      var i = 0;
      var halt = false;
      while (i < 4 && !halt) {
        final b = isInput.readUByte();
        halt = (b & 0x80) == 0;
        recordLength += (b & 0x7F) << (i * 7);
        i++;
      }

      if (recordFilter == null || recordFilter!.contains(recordId)) {
        final buff = Uint8List(recordLength);
        if (recordLength > 0) {
          isInput.readFully(buff);
        }
        handleRecord(recordId, buff);
      } else {
        for (var k = 0; k < recordLength; k++) {
          isInput.readByte();
        }
      }
    }
  }

  void handleRecord(int recordType, Uint8List data);
}

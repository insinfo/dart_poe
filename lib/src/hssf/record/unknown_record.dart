// Port of org.apache.poi.hssf.record.UnknownRecord
library;

import 'dart:typed_data';

import '../../common/io/little_endian_output.dart';
import 'record.dart';

class UnknownRecord extends Record {
  @override
  final int sid;
  final Uint8List data;

  UnknownRecord(this.sid, this.data);

  @override
  int get dataSize => data.length;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.write(data);
  }
}

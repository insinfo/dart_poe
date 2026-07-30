// Port of org.apache.poi.hssf.record.EOFRecord (End of File)
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

class EOFRecord extends Record {
  static const int recordSid = 0x000A;

  const EOFRecord();

  factory EOFRecord.parse(RecordInputStream ris) {
    if (ris.available > 0) ris.readRemainder();
    return const EOFRecord();
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 0;

  @override
  void serializeValue(LittleEndianOutput out) {}
}

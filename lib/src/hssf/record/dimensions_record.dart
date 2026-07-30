// Port of org.apache.poi.hssf.record.DimensionsRecord
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

class DimensionsRecord extends Record {
  static const int recordSid = 0x0200;

  int firstRow;
  int lastRow;
  int firstCol;
  int lastCol;

  DimensionsRecord({
    this.firstRow = 0,
    this.lastRow = 0,
    this.firstCol = 0,
    this.lastCol = 0,
  });

  factory DimensionsRecord.parse(RecordInputStream ris) {
    final fr = ris.readInt();
    final lr = ris.readInt();
    final fc = ris.readUShort();
    final lc = ris.readUShort();
    if (ris.available > 0) ris.readRemainder();

    return DimensionsRecord(
      firstRow: fr,
      lastRow: lr,
      firstCol: fc,
      lastCol: lc,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 14;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeInt(firstRow);
    out.writeInt(lastRow);
    out.writeShort(firstCol);
    out.writeShort(lastCol);
    out.writeShort(0); // zero
  }
}

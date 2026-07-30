// Port of org.apache.poi.hssf.record.RowRecord
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

class RowRecord extends Record {
  static const int recordSid = 0x0208;

  int rowNumber;
  int firstCol;
  int lastCol;
  int height; // em twips (1/20 de ponto)
  int options;

  RowRecord({
    required this.rowNumber,
    this.firstCol = 0,
    this.lastCol = 0,
    this.height = 0x0100,
    this.options = 0x0100,
  });

  factory RowRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final fc = ris.readUShort();
    final lc = ris.readUShort();
    final ht = ris.readUShort();
    ris.readUShort(); // optimize
    ris.readUShort(); // reserved
    final opts = ris.readInt();
    if (ris.available > 0) ris.readRemainder();

    return RowRecord(
      rowNumber: r,
      firstCol: fc,
      lastCol: lc,
      height: ht,
      options: opts,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 16;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(rowNumber);
    out.writeShort(firstCol);
    out.writeShort(lastCol);
    out.writeShort(height);
    out.writeShort(0); // optimize
    out.writeShort(0); // reserved
    out.writeInt(options);
  }
}

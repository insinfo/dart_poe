// Port of org.apache.poi.hssf.record.DVALRecord
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// DVAL (0x01B2): Cabeçalho da tabela de validação de dados em BIFF8.
class DVALRecord extends Record {
  static const int recordSid = 0x01B2;

  int options;
  int horizPos;
  int vertPos;
  int cboId;
  int dvNo;

  DVALRecord({
    this.options = 0,
    this.horizPos = 0,
    this.vertPos = 0,
    this.cboId = 0xFFFFFFFF,
    this.dvNo = 0,
  });

  factory DVALRecord.parse(RecordInputStream ris) {
    final options = ris.readShort();
    final horizPos = ris.readInt();
    final vertPos = ris.readInt();
    final cboId = ris.readInt();
    final dvNo = ris.readInt();
    if (ris.available > 0) ris.readRemainder();
    return DVALRecord(
      options: options,
      horizPos: horizPos,
      vertPos: vertPos,
      cboId: cboId,
      dvNo: dvNo,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 18;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(options);
    out.writeInt(horizPos);
    out.writeInt(vertPos);
    out.writeInt(cboId);
    out.writeInt(dvNo);
  }
}

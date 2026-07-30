// Port of org.apache.poi.hssf.record.BoundSheetRecord
library;

import '../../common/io/biff_string_util.dart';
import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

class BoundSheetRecord extends Record {
  static const int recordSid = 0x0085;

  int bofOffset;
  int visibility;
  int sheetType;
  String sheetName;

  BoundSheetRecord({
    required this.sheetName,
    this.bofOffset = 0,
    this.visibility = 0,
    this.sheetType = 0,
  });

  factory BoundSheetRecord.parse(RecordInputStream ris) {
    final bofOffset = ris.readInt();
    final visibility = ris.readUByte();
    final sheetType = ris.readUByte();
    final nameLen = ris.readUByte();
    final sheetName = BiffStringUtil.readUnicodeStringWithCount(ris, nameLen);
    if (ris.available > 0) ris.readRemainder();

    return BoundSheetRecord(
      sheetName: sheetName,
      bofOffset: bofOffset,
      visibility: visibility,
      sheetType: sheetType,
    );
  }

  @override
  int get sid => recordSid;

  bool get _is16Bit => sheetName.codeUnits.any((c) => c > 0xFF);

  @override
  int get dataSize => 6 + 1 + 1 + (_is16Bit ? sheetName.length * 2 : sheetName.length);

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeInt(bofOffset);
    out.writeByte(visibility);
    out.writeByte(sheetType);
    out.writeByte(sheetName.length);
    BiffStringUtil.writeUnicodeStringFlagAndChars(out, sheetName);
  }
}

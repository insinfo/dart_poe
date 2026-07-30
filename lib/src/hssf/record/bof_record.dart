// Port of org.apache.poi.hssf.record.BOFRecord (Beginning of File)
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

class BOFRecord extends Record {
  static const int recordSid = 0x0809;

  static const int typeWorkbook = 0x0005;
  static const int typeWorksheet = 0x0010;
  static const int typeChart = 0x0020;
  static const int typeMacro = 0x0040;

  final int version; // 0x0600 (BIFF8)
  final int type; // typeWorkbook ou typeWorksheet
  final int build; // 0x0DBB (Excel 97)
  final int buildYear; // 0x07CC (1996)
  final int historyFlags; // 0x000000C1
  final int requiredVersion; // 0x00000006 (BIFF8)

  BOFRecord({
    this.version = 0x0600,
    required this.type,
    this.build = 0x0DBB,
    this.buildYear = 0x07CC,
    this.historyFlags = 0x000000C1,
    this.requiredVersion = 0x00000006,
  });

  factory BOFRecord.createWorkbook() => BOFRecord(type: typeWorkbook);
  factory BOFRecord.createSheet() => BOFRecord(type: typeWorksheet);

  factory BOFRecord.parse(RecordInputStream ris) {
    final version = ris.readUShort();
    final type = ris.readUShort();
    final build = ris.readUShort();
    final buildYear = ris.readUShort();
    var historyFlags = 0;
    var requiredVersion = 6;
    if (ris.available >= 8) {
      historyFlags = ris.readInt();
      requiredVersion = ris.readInt();
    }
    // consumir bytes remanescentes se houver
    if (ris.available > 0) ris.readRemainder();

    return BOFRecord(
      version: version,
      type: type,
      build: build,
      buildYear: buildYear,
      historyFlags: historyFlags,
      requiredVersion: requiredVersion,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 16;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(version);
    out.writeShort(type);
    out.writeShort(build);
    out.writeShort(buildYear);
    out.writeInt(historyFlags);
    out.writeInt(requiredVersion);
  }
}

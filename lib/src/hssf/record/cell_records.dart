// Port of org.apache.poi.hssf.record.CellRecord (LabelSST, NumberRecord, BlankRecord, FormulaRecord)
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

abstract class CellRecord extends Record {
  int row;
  int column;
  int xfIndex;

  CellRecord({
    required this.row,
    required this.column,
    this.xfIndex = 0x000F,
  });
}

class LabelSSTRecord extends CellRecord {
  static const int recordSid = 0x00FD;
  int sstIndex;

  LabelSSTRecord({
    required super.row,
    required super.column,
    required this.sstIndex,
    super.xfIndex,
  });

  factory LabelSSTRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final sst = ris.readInt();
    if (ris.available > 0) ris.readRemainder();
    return LabelSSTRecord(row: r, column: c, sstIndex: sst, xfIndex: xf);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 10;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
    out.writeInt(sstIndex);
  }
}

class NumberRecord extends CellRecord {
  static const int recordSid = 0x0203;
  double value;

  NumberRecord({
    required super.row,
    required super.column,
    required this.value,
    super.xfIndex,
  });

  factory NumberRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final val = ris.readDouble();
    if (ris.available > 0) ris.readRemainder();
    return NumberRecord(row: r, column: c, value: val, xfIndex: xf);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 14;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
    out.writeDouble(value);
  }
}

class BlankRecord extends CellRecord {
  static const int recordSid = 0x0201;

  BlankRecord({
    required super.row,
    required super.column,
    super.xfIndex,
  });

  factory BlankRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    if (ris.available > 0) ris.readRemainder();
    return BlankRecord(row: r, column: c, xfIndex: xf);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 6;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
  }
}

class FormulaRecord extends CellRecord {
  static const int recordSid = 0x0006;
  double value;
  int options;

  FormulaRecord({
    required super.row,
    required super.column,
    this.value = 0,
    this.options = 0,
    super.xfIndex,
  });

  factory FormulaRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final val = ris.readDouble();
    final opts = ris.readUShort();
    if (ris.available > 0) ris.readRemainder();
    return FormulaRecord(row: r, column: c, value: val, options: opts, xfIndex: xf);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 16;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
    out.writeDouble(value);
    out.writeShort(options);
    out.writeInt(0); // reserved
  }
}

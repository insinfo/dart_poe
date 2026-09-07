// Port of org.apache.poi.hssf.record.CFHeaderRecord
library;

import '../../common/io/little_endian_output.dart';
import '../../ss/util/cell_range_address.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// CFHEADER (0x01B0): Cabeçalho do bloco de formatação condicional em BIFF8.
class CFHeaderRecord extends Record {
  static const int recordSid = 0x01B0;

  int numberOfConditionalFormats;
  int needRecalculationAndId;
  CellRangeAddress enclosingCellRange;
  CellRangeAddressList cellRanges;

  CFHeaderRecord({
    this.numberOfConditionalFormats = 0,
    this.needRecalculationAndId = 0,
    CellRangeAddress? enclosingCellRange,
    CellRangeAddressList? cellRanges,
  })  : enclosingCellRange = enclosingCellRange ?? CellRangeAddress(0, 0, 0, 0),
        cellRanges = cellRanges ?? CellRangeAddressList();

  factory CFHeaderRecord.parse(RecordInputStream ris) {
    final numcf = ris.readShort();
    final needRecalc = ris.readShort();
    final firstRow = ris.readUShort();
    final lastRow = ris.readUShort();
    final firstCol = ris.readUShort();
    final lastCol = ris.readUShort();
    final enclosing = CellRangeAddress(firstRow, lastRow, firstCol, lastCol);
    final ranges = CellRangeAddressList.read(ris);
    if (ris.available > 0) ris.readRemainder();

    return CFHeaderRecord(
      numberOfConditionalFormats: numcf,
      needRecalculationAndId: needRecalc,
      enclosingCellRange: enclosing,
      cellRanges: ranges,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 4 + 8 + cellRanges.serializedSize;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(numberOfConditionalFormats);
    out.writeShort(needRecalculationAndId);
    out.writeShort(enclosingCellRange.firstRow);
    out.writeShort(enclosingCellRange.lastRow);
    out.writeShort(enclosingCellRange.firstCol);
    out.writeShort(enclosingCellRange.lastCol);
    cellRanges.serialize(out);
  }
}

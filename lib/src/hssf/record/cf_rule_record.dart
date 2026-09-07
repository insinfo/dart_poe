// Port of org.apache.poi.hssf.record.CFRuleRecord
library;

import 'dart:typed_data';

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// CFRULE (0x01B1): Registro de regra de formatação condicional em BIFF8.
class CFRuleRecord extends Record {
  static const int recordSid = 0x01B1;

  int conditionType;
  int comparisonOperation;
  int formattingOptions;
  int formattingNotUsed;
  Uint8List formula1Tokens;
  Uint8List formula2Tokens;

  CFRuleRecord({
    required this.conditionType,
    this.comparisonOperation = 0,
    this.formattingOptions = 0x003FFFFF,
    this.formattingNotUsed = 0x8002,
    Uint8List? formula1Tokens,
    Uint8List? formula2Tokens,
  })  : formula1Tokens = formula1Tokens ?? Uint8List(0),
        formula2Tokens = formula2Tokens ?? Uint8List(0);

  factory CFRuleRecord.parse(RecordInputStream ris) {
    final condType = ris.readByte();
    final compOp = ris.readByte();
    final f1Len = ris.readUShort();
    final f2Len = ris.readUShort();
    final fmtOptions = ris.readInt();
    final fmtNotUsed = ris.readShort();

    final f1Tokens = Uint8List(f1Len);
    if (f1Len > 0) ris.readFully(f1Tokens);

    final f2Tokens = Uint8List(f2Len);
    if (f2Len > 0) ris.readFully(f2Tokens);

    if (ris.available > 0) ris.readRemainder();

    return CFRuleRecord(
      conditionType: condType,
      comparisonOperation: compOp,
      formattingOptions: fmtOptions,
      formattingNotUsed: fmtNotUsed,
      formula1Tokens: f1Tokens,
      formula2Tokens: f2Tokens,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 6 + 6 + formula1Tokens.length + formula2Tokens.length;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeByte(conditionType);
    out.writeByte(comparisonOperation);
    out.writeShort(formula1Tokens.length);
    out.writeShort(formula2Tokens.length);
    out.writeInt(formattingOptions);
    out.writeShort(formattingNotUsed);
    if (formula1Tokens.isNotEmpty) out.write(formula1Tokens);
    if (formula2Tokens.isNotEmpty) out.write(formula2Tokens);
  }
}

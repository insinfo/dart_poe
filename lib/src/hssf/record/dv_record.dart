// Port of org.apache.poi.hssf.record.DVRecord
library;

import 'dart:typed_data';

import '../../common/io/biff_string_util.dart';
import '../../common/io/little_endian_output.dart';
import '../../ss/util/cell_range_address.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// DV (0x01BE): Registro de validação de dados em BIFF8.
class DVRecord extends Record {
  static const int recordSid = 0x01BE;

  int optionFlags;
  String? promptTitle;
  String? errorTitle;
  String? promptText;
  String? errorText;
  int notUsed1;
  Uint8List formula1Tokens;
  int notUsed2;
  Uint8List formula2Tokens;
  CellRangeAddressList regions;

  DVRecord({
    this.optionFlags = 0,
    this.promptTitle,
    this.errorTitle,
    this.promptText,
    this.errorText,
    this.notUsed1 = 0x3FE0,
    Uint8List? formula1Tokens,
    this.notUsed2 = 0x0000,
    Uint8List? formula2Tokens,
    CellRangeAddressList? regions,
  })  : formula1Tokens = formula1Tokens ?? Uint8List(0),
        formula2Tokens = formula2Tokens ?? Uint8List(0),
        regions = regions ?? CellRangeAddressList();

  factory DVRecord.parse(RecordInputStream ris) {
    final optionFlags = ris.readInt();
    final promptTitle = _resolveTitleString(BiffStringUtil.readUnicodeString(ris));
    final errorTitle = _resolveTitleString(BiffStringUtil.readUnicodeString(ris));
    final promptText = _resolveTitleString(BiffStringUtil.readUnicodeString(ris));
    final errorText = _resolveTitleString(BiffStringUtil.readUnicodeString(ris));

    final size1 = ris.readUShort();
    final notUsed1 = ris.readShort();
    final formula1Tokens = Uint8List(size1);
    if (size1 > 0) ris.readFully(formula1Tokens);

    final size2 = ris.readUShort();
    final notUsed2 = ris.readShort();
    final formula2Tokens = Uint8List(size2);
    if (size2 > 0) ris.readFully(formula2Tokens);

    final regions = CellRangeAddressList.read(ris);
    if (ris.available > 0) ris.readRemainder();

    return DVRecord(
      optionFlags: optionFlags,
      promptTitle: promptTitle,
      errorTitle: errorTitle,
      promptText: promptText,
      errorText: errorText,
      notUsed1: notUsed1,
      formula1Tokens: formula1Tokens,
      notUsed2: notUsed2,
      formula2Tokens: formula2Tokens,
      regions: regions,
    );
  }

  int get dataType => optionFlags & 0x0F;
  int get errorStyle => (optionFlags >> 4) & 0x07;
  bool get isExplicitList => (optionFlags & 0x80) != 0;
  bool get emptyCellAllowed => (optionFlags & 0x100) != 0;
  bool get suppressDropDownArrow => (optionFlags & 0x200) != 0;
  bool get showPromptBox => (optionFlags & 0x40000) != 0;
  bool get showErrorBox => (optionFlags & 0x80000) != 0;
  int get conditionOperator => (optionFlags >> 20) & 0x07;

  static String _resolveTitleText(String? str) {
    if (str == null || str.isEmpty) return '\x00';
    return str;
  }

  static String? _resolveTitleString(String str) {
    if (str.isEmpty || str == '\x00') return null;
    return str;
  }

  static int _unicodeStringSize(String s) {
    final is16Bit = s.codeUnits.any((c) => c > 0xFF);
    return 3 + s.length * (is16Bit ? 2 : 1);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize {
    var size = 4 + 2 + 2 + 2 + 2; // optionFlags + size1 + notUsed1 + size2 + notUsed2
    size += _unicodeStringSize(_resolveTitleText(promptTitle));
    size += _unicodeStringSize(_resolveTitleText(errorTitle));
    size += _unicodeStringSize(_resolveTitleText(promptText));
    size += _unicodeStringSize(_resolveTitleText(errorText));
    size += formula1Tokens.length;
    size += formula2Tokens.length;
    size += regions.serializedSize;
    return size;
  }

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeInt(optionFlags);
    BiffStringUtil.writeUnicodeString(out, _resolveTitleText(promptTitle));
    BiffStringUtil.writeUnicodeString(out, _resolveTitleText(errorTitle));
    BiffStringUtil.writeUnicodeString(out, _resolveTitleText(promptText));
    BiffStringUtil.writeUnicodeString(out, _resolveTitleText(errorText));

    out.writeShort(formula1Tokens.length);
    out.writeShort(notUsed1);
    if (formula1Tokens.isNotEmpty) out.write(formula1Tokens);

    out.writeShort(formula2Tokens.length);
    out.writeShort(notUsed2);
    if (formula2Tokens.isNotEmpty) out.write(formula2Tokens);

    regions.serialize(out);
  }
}

// Port of org.apache.poi.hssf.record.ProtectRecord and PasswordRecord
library;

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// PROTECT (0x0012): Indica se a planilha está protegida.
class ProtectRecord extends Record {
  static const int recordSid = 0x0012;

  bool isProtected;

  ProtectRecord({this.isProtected = false});

  factory ProtectRecord.parse(RecordInputStream ris) {
    final options = ris.readShort();
    if (ris.available > 0) ris.readRemainder();
    return ProtectRecord(isProtected: (options & 0x0001) != 0);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 2;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(isProtected ? 1 : 0);
  }
}

/// PASSWORD (0x0013): Armazena o hash XOR de 16 bits da senha da planilha.
class PasswordRecord extends Record {
  static const int recordSid = 0x0013;

  int passwordHash;

  PasswordRecord(this.passwordHash);

  factory PasswordRecord.parse(RecordInputStream ris) {
    final hash = ris.readUShort();
    if (ris.available > 0) ris.readRemainder();
    return PasswordRecord(hash);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 2;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(passwordHash);
  }
}

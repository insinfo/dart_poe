// Port of org.apache.poi.hssf.record.Record
library;

import 'dart:typed_data';

import '../../common/io/little_endian_output.dart';

abstract class Record {
  const Record();

  /// Identificador do tipo de registro BIFF8 (ex.: 0x0809 para BOF).
  int get sid;

  /// Tamanho do payload do registro (sem o cabeçalho de 4 bytes).
  int get dataSize;

  /// Tamanho total do registro em bytes (cabeçalho + payload).
  int get recordSize => 4 + dataSize;

  /// Serializa o payload do registro no buffer [out].
  void serializeValue(LittleEndianOutput out);

  /// Serializa o registro completo (cabeçalho de 4 bytes + payload) em [out].
  int serialize(LittleEndianOutput out) {
    out.writeShort(sid);
    out.writeShort(dataSize);
    serializeValue(out);
    return recordSize;
  }

  /// Converte o registro completo em um array de bytes nativos.
  Uint8List serializeToBytes() {
    final buf = Uint8List(recordSize);
    final out = LittleEndianByteArrayOutputStream(buf);
    serialize(out);
    return buf;
  }
}

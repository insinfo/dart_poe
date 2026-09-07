// Port of org.apache.poi.xssf.binary.XSSFBUtils
library;

import 'dart:typed_data';
import '../../common/io/little_endian.dart';
import '../../common/io/little_endian_output.dart';

class XSSFBUtils {
  XSSFBUtils._();

  /// Lê um XLWideString (4 bytes de contagem de caracteres UTF-16, seguidos pelos bytes UTF-16LE).
  /// Retorna o número de bytes consumidos (4 + numChars * 2).
  static int readXLWideString(Uint8List data, int offset, StringBuffer sb) {
    if (offset + 4 > data.length) {
      throw FormatException('Offset fora dos limites lendo tamanho de string');
    }
    final numChars = LittleEndian.getUInt(data, offset);
    final numBytes = numChars * 2;
    final strOffset = offset + 4;
    if (strOffset + numBytes > data.length) {
      throw FormatException('String binária ultrapassa o tamanho do registro');
    }

    final units = List<int>.generate(
      numChars,
      (i) => (data[strOffset + i * 2 + 1] << 8) | data[strOffset + i * 2],
    );
    sb.write(String.fromCharCodes(units));
    return 4 + numBytes;
  }

  /// Lê um XLNullableWideString. Se a contagem for 0xFFFFFFFF, indica nulo.
  static int readXLNullableWideString(
      Uint8List data, int offset, StringBuffer sb) {
    if (offset + 4 > data.length) return 0;
    final numChars = LittleEndian.getUInt(data, offset);
    if (numChars == 0xFFFFFFFF) return 4;
    return readXLWideString(data, offset, sb);
  }

  /// Retorna um inteiro de 24 bits little-endian (usado nos índices de estilo em células XLSB).
  static int get24BitInt(Uint8List data, int offset) {
    final b0 = data[offset] & 0xFF;
    final b1 = data[offset + 1] & 0xFF;
    final b2 = data[offset + 2] & 0xFF;
    return (b2 << 16) | (b1 << 8) | b0;
  }

  /// Escreve uma string no formato XLWideString (4 bytes de tamanho + caracteres UTF-16LE).
  static void writeXLWideString(LittleEndianOutput out, String str) {
    out.writeInt(str.length);
    for (var i = 0; i < str.length; i++) {
      out.writeShort(str.codeUnitAt(i));
    }
  }

  /// Escreve um registro XLSB completo com ID (1 ou 2 bytes) e tamanho VLQ (LEB128).
  static void writeRecord(LittleEndianOutput out, int recordId, Uint8List data) {
    // Record ID
    if (recordId >= 128) {
      out.writeByte((recordId & 0x7F) | 0x80);
      out.writeByte((recordId >> 7) & 0x7F);
    } else {
      out.writeByte(recordId & 0x7F);
    }

    // Record Length (LEB128 / VLQ)
    var len = data.length;
    while (len >= 0x80) {
      out.writeByte((len & 0x7F) | 0x80);
      len >>= 7;
    }
    out.writeByte(len & 0x7F);

    if (data.isNotEmpty) {
      out.write(data);
    }
  }
}

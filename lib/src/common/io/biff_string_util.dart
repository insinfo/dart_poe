// Port of org.apache.poi.util.StringUtil (BIFF8 Unicode Strings)
library;

import 'dart:convert';
import 'dart:typed_data';

import 'little_endian_input.dart';
import 'little_endian_output.dart';

class BiffStringUtil {
  BiffStringUtil._();

  /// Le uma string BIFF8 com contador de 16-bits a partir de um [LittleEndianInput].
  static String readUnicodeString(LittleEndianInput in_) {
    final charCount = in_.readUShort();
    return readUnicodeStringWithCount(in_, charCount);
  }

  /// Le uma string BIFF8 com contador explicito de caracteres [charCount].
  /// O byte de flags (grbit) esta SEMPRE presente no BIFF8, mesmo para
  /// charCount==0 (fidelidade a XLUnicodeRichExtendedString).
  static String readUnicodeStringWithCount(LittleEndianInput in_, int charCount) {
    final flag = in_.readUByte();
    final is16Bit = (flag & 0x01) != 0;
    final hasFarEast = (flag & 0x04) != 0;
    final hasRichText = (flag & 0x08) != 0;

    var runCount = 0;
    if (hasRichText) {
      runCount = in_.readUShort();
    }
    var cbExtRst = 0;
    if (hasFarEast) {
      cbExtRst = in_.readInt();
    }

    String result;
    if (is16Bit) {
      final chars = <int>[];
      for (var i = 0; i < charCount; i++) {
        chars.add(in_.readUShort());
      }
      result = String.fromCharCodes(chars);
    } else {
      final bytes = Uint8List(charCount);
      in_.readFully(bytes);
      result = latin1.decode(bytes);
    }

    // Pular dados de formatação (RichText e FarEast) se existirem
    if (hasRichText && runCount > 0) {
      final dummy = Uint8List(runCount * 4);
      in_.readFully(dummy);
    }
    if (hasFarEast && cbExtRst > 0) {
      final dummy = Uint8List(cbExtRst);
      in_.readFully(dummy);
    }

    return result;
  }

  /// Escreve uma string BIFF8 com contador de 16-bits.
  static void writeUnicodeString(LittleEndianOutput out, String str) {
    out.writeShort(str.length);
    writeUnicodeStringFlagAndChars(out, str);
  }

  /// Escreve a flag e os caracteres (comprimindo para Latin1 quando possivel).
  static void writeUnicodeStringFlagAndChars(LittleEndianOutput out, String str) {
    if (str.isEmpty) {
      out.writeByte(0);
      return;
    }

    final is16Bit = str.codeUnits.any((c) => c > 0xFF);
    if (is16Bit) {
      out.writeByte(0x01); // 16-bit
      for (final charCode in str.codeUnits) {
        out.writeShort(charCode);
      }
    } else {
      out.writeByte(0x00); // 8-bit Latin1
      out.write(latin1.encode(str));
    }
  }
}

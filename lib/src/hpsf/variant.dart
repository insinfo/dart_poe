// Port of org.apache.poi.hpsf.Variant
library;

import 'dart:convert';
import 'dart:typed_data';

import '../common/io/little_endian.dart';

class VariantType {
  VariantType._();
  static const int vtEmpty = 0;
  static const int vtI2 = 2;
  static const int vtI4 = 3;
  static const int vtR4 = 4;
  static const int vtR8 = 5;
  static const int vtBool = 11;
  static const int vtI8 = 20;
  static const int vtLpstr = 30;
  static const int vtLpwstr = 31;
  static const int vtFiletime = 64;
  static const int vtBlob = 65;
}

class Variant {
  Variant._();

  static const int _filetimeDiffEpoch1601To1970 = 116444736000000000;

  static DateTime filetimeToDateTime(int filetime) {
    final millis = (filetime - _filetimeDiffEpoch1601To1970) ~/ 10000;
    return DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
  }

  static int dateTimeToFiletime(DateTime dt) {
    final utc = dt.toUtc();
    return (utc.millisecondsSinceEpoch * 10000) + _filetimeDiffEpoch1601To1970;
  }

  /// Lê o valor Variant a partir de [bytes] na posição [offset].
  /// Retorna um par de (valor, bytesLidos).
  static (dynamic, int) read(Uint8List bytes, int offset) {
    if (offset + 4 > bytes.length) return (null, 0);
    final type = LittleEndian.getInt(bytes, offset);
    var pos = offset + 4;

    switch (type) {
      case VariantType.vtEmpty:
        return (null, 4);
      case VariantType.vtI2:
        return (LittleEndian.getShort(bytes, pos), 6);
      case VariantType.vtI4:
        return (LittleEndian.getInt(bytes, pos), 8);
      case VariantType.vtR8:
        return (LittleEndian.getDouble(bytes, pos), 12);
      case VariantType.vtBool:
        final b = LittleEndian.getShort(bytes, pos);
        return (b != 0, 6);
      case VariantType.vtLpstr:
        final len = LittleEndian.getInt(bytes, pos);
        pos += 4;
        if (pos + len > bytes.length) return ('', pos - offset);
        var strBytes = bytes.sublist(pos, pos + len);
        if (strBytes.isNotEmpty && strBytes.last == 0) {
          strBytes = strBytes.sublist(0, strBytes.length - 1);
        }
        final str = utf8.decode(strBytes, allowMalformed: true);
        return (str, 4 + 4 + len);
      case VariantType.vtLpwstr:
        final charCount = LittleEndian.getInt(bytes, pos);
        pos += 4;
        final byteLen = charCount * 2;
        if (pos + byteLen > bytes.length) return ('', pos - offset);
        final chars = <int>[];
        for (var i = 0; i < byteLen - 1; i += 2) {
          final ch = LittleEndian.getUShort(bytes, pos + i);
          if (ch == 0) break;
          chars.add(ch);
        }
        return (String.fromCharCodes(chars), 4 + 4 + byteLen);
      case VariantType.vtFiletime:
        final low = LittleEndian.getUInt(bytes, pos);
        final high = LittleEndian.getUInt(bytes, pos + 4);
        final ft = (high << 32) | low;
        return (filetimeToDateTime(ft), 12);
      case VariantType.vtBlob:
        final len = LittleEndian.getInt(bytes, pos);
        pos += 4;
        final blob = bytes.sublist(pos, pos + len);
        return (blob, 4 + 4 + len);
      default:
        return (null, 4);
    }
  }

  /// Serializa um valor tipado para bytes no formato Variant.
  static Uint8List write(dynamic value) {
    if (value == null) {
      final b = Uint8List(4);
      LittleEndian.putInt(b, 0, VariantType.vtEmpty);
      return b;
    }
    if (value is bool) {
      final b = Uint8List(6);
      LittleEndian.putInt(b, 0, VariantType.vtBool);
      LittleEndian.putShort(b, 4, value ? -1 : 0);
      return b;
    }
    if (value is int) {
      final b = Uint8List(8);
      LittleEndian.putInt(b, 0, VariantType.vtI4);
      LittleEndian.putInt(b, 4, value);
      return b;
    }
    if (value is double) {
      final b = Uint8List(12);
      LittleEndian.putInt(b, 0, VariantType.vtR8);
      LittleEndian.putDouble(b, 4, value);
      return b;
    }
    if (value is String) {
      final strBytes = utf8.encode(value);
      final len = strBytes.length + 1; // null-terminated
      final b = Uint8List(4 + 4 + len);
      LittleEndian.putInt(b, 0, VariantType.vtLpstr);
      LittleEndian.putInt(b, 4, len);
      b.setRange(8, 8 + strBytes.length, strBytes);
      b[8 + strBytes.length] = 0;
      return b;
    }
    if (value is DateTime) {
      final ft = dateTimeToFiletime(value);
      final b = Uint8List(12);
      LittleEndian.putInt(b, 0, VariantType.vtFiletime);
      LittleEndian.putUInt(b, 4, ft & 0xFFFFFFFF);
      LittleEndian.putUInt(b, 8, (ft >> 32) & 0xFFFFFFFF);
      return b;
    }
    if (value is Uint8List) {
      final b = Uint8List(4 + 4 + value.length);
      LittleEndian.putInt(b, 0, VariantType.vtBlob);
      LittleEndian.putInt(b, 4, value.length);
      b.setRange(8, 8 + value.length, value);
      return b;
    }
    throw ArgumentError('Tipo não suportado para Variant: ${value.runtimeType}');
  }
}

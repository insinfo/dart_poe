// port of org.apache.poi.util.LittleEndian / LittleEndianConsts
//
// Leitura/escrita little-endian sobre listas de bytes. Base para BIFF (.xls),
// records BIFF e Ptg. XLSX (ZIP+XML) nao usa isto no caminho quente, mas as
// constantes/utilitarios sao uteis desde ja. Ver docs/03-mapa-poi.md.
library;

import 'dart:typed_data';

/// Constantes de tamanho (bytes) — espelha LittleEndianConsts.
class LittleEndianConsts {
  LittleEndianConsts._();
  static const int byteSize = 1;
  static const int shortSize = 2;
  static const int intSize = 4;
  static const int longSize = 8;
  static const int doubleSize = 8;
}

/// Funcoes estaticas de (de)serializacao little-endian.
///
/// Todas operam sobre [Uint8List] + offset, como o POI opera sobre `byte[]`.
class LittleEndian {
  LittleEndian._();

  static int getUByte(Uint8List data, int offset) => data[offset] & 0xff;

  static int getByte(Uint8List data, int offset) {
    final v = data[offset] & 0xff;
    return v < 0x80 ? v : v - 0x100;
  }

  static int getUShort(Uint8List data, int offset) =>
      (data[offset] & 0xff) | ((data[offset + 1] & 0xff) << 8);

  static int getShort(Uint8List data, int offset) {
    final v = getUShort(data, offset);
    return v < 0x8000 ? v : v - 0x10000;
  }

  /// Inteiro sem sinal de 32 bits (retornado como int Dart de 64 bits).
  static int getUInt(Uint8List data, int offset) =>
      (data[offset] & 0xff) |
      ((data[offset + 1] & 0xff) << 8) |
      ((data[offset + 2] & 0xff) << 16) |
      ((data[offset + 3] & 0xff) << 24);

  /// Inteiro com sinal de 32 bits.
  static int getInt(Uint8List data, int offset) {
    final v = getUInt(data, offset);
    return v < 0x80000000 ? v : v - 0x100000000;
  }

  /// Inteiro com sinal de 64 bits (int nativo do Dart na VM; na web pode
  /// perder precisao acima de 2^53 — relevante so p/ BIFF, fora do MVP XLSX).
  static int getLong(Uint8List data, int offset) {
    var result = 0;
    for (var i = 7; i >= 0; i--) {
      result = (result << 8) | (data[offset + i] & 0xff);
    }
    return result;
  }

  static double getDouble(Uint8List data, int offset) =>
      ByteData.sublistView(data, offset, offset + 8)
          .getFloat64(0, Endian.little);

  static void putUShort(Uint8List data, int offset, int value) {
    data[offset] = value & 0xff;
    data[offset + 1] = (value >> 8) & 0xff;
  }

  static void putShort(Uint8List data, int offset, int value) =>
      putUShort(data, offset, value & 0xffff);

  static void putUInt(Uint8List data, int offset, int value) {
    data[offset] = value & 0xff;
    data[offset + 1] = (value >> 8) & 0xff;
    data[offset + 2] = (value >> 16) & 0xff;
    data[offset + 3] = (value >> 24) & 0xff;
  }

  static void putInt(Uint8List data, int offset, int value) =>
      putUInt(data, offset, value & 0xffffffff);

  static void putLong(Uint8List data, int offset, int value) {
    var v = value;
    for (var i = 0; i < 8; i++) {
      data[offset + i] = v & 0xff;
      v >>= 8;
    }
  }

  static void putDouble(Uint8List data, int offset, double value) =>
      ByteData.sublistView(data, offset, offset + 8)
          .setFloat64(0, value, Endian.little);
}

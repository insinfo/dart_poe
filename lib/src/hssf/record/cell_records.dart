// Port of org.apache.poi.hssf.record.CellRecord (LabelSST, NumberRecord,
// BlankRecord, FormulaRecord, RKRecord, MulRKRecord, MulBlankRecord, LabelRecord)
library;

import 'dart:typed_data';

import '../../common/io/biff_string_util.dart';
import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// Decodifica um valor RK (org.apache.poi.hssf.util.RKUtil.decodeNumber).
///
/// Reconstrucao do double via ByteData (em vez do `<<34` do POI) para funcionar
/// tambem na web, onde int e limitado a 53 bits.
double decodeRk(int rk) {
  double v;
  if ((rk & 0x02) != 0) {
    v = (rk >> 2).toDouble(); // inteiro (os 30 bits altos)
  } else {
    // os 30 bits altos sao os 30 bits mais significativos de um double IEEE754
    final bd = ByteData(8)
      ..setUint32(4, (rk & 0xFFFFFFFC).toUnsigned(32), Endian.little);
    v = bd.getFloat64(0, Endian.little);
  }
  if ((rk & 0x01) != 0) v /= 100; // bit 0: dividir por 100
  return v;
}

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
  bool isStringResult;
  String? cachedStringResult;

  /// Bytes crus dos tokens Ptg (`rgce`), SEM o campo `cce` (que e derivado
  /// como `tokenBytes!.length` na hora de serializar). `null` quando a
  /// formula nao pode ser re-serializada nesta fatia (fica so com o valor
  /// cacheado, `cce=0`, igual ao comportamento anterior a fatia de tokens).
  Uint8List? tokenBytes;

  FormulaRecord({
    required super.row,
    required super.column,
    this.value = 0,
    this.options = 0,
    super.xfIndex,
    this.tokenBytes,
    this.isStringResult = false,
    this.cachedStringResult,
  });

  factory FormulaRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final rawResultBytes = Uint8List(8);
    ris.readFully(rawResultBytes);
    var isStr = false;
    double val = 0;
    if (rawResultBytes[6] == 0xFF && rawResultBytes[7] == 0xFF) {
      if (rawResultBytes[0] == 0) {
        isStr = true;
      }
    } else {
      val = ByteData.sublistView(rawResultBytes).getFloat64(0, Endian.little);
    }
    final opts = ris.readUShort();
    if (ris.available >= 4) ris.readInt(); // chn (reservado)
    Uint8List? tokens;
    if (ris.available >= 2) {
      final cce = ris.readUShort();
      if (cce > 0) {
        final n = cce <= ris.available ? cce : ris.available;
        final buf = Uint8List(n);
        ris.readFully(buf);
        tokens = buf;
      }
    }
    // Dados extras (ex.: constantes de tArray), fora do escopo desta fatia:
    // descartados sem impedir a leitura do restante do arquivo.
    if (ris.available > 0) ris.readRemainder();
    return FormulaRecord(
      row: r,
      column: c,
      value: val,
      options: opts,
      xfIndex: xf,
      tokenBytes: tokens,
      isStringResult: isStr,
    );
  }

  @override
  int get sid => recordSid;

  // BIFF8 FORMULA: rw(2) col(2) ixfe(2) result(8) grbit(2) chn(4) cce(2) rgce(cce).
  // Sem tokens de formula (cce=0): 22 bytes.
  @override
  int get dataSize => 22 + (tokenBytes?.length ?? 0);

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
    if (isStringResult) {
      out.writeByte(0);
      out.writeByte(0);
      out.writeByte(0);
      out.writeByte(0);
      out.writeByte(0);
      out.writeByte(0);
      out.writeByte(0xFF);
      out.writeByte(0xFF);
    } else {
      out.writeDouble(value);
    }
    out.writeShort(options);
    out.writeInt(0); // chn (reservado)
    final tokens = tokenBytes;
    out.writeShort(tokens?.length ?? 0); // cce
    if (tokens != null) out.write(tokens);
  }
}

/// RK: numero em formato compacto (0x027E). rw(2) col(2) ixfe(2) rk(4).
class RKRecord extends CellRecord {
  static const int recordSid = 0x027E;
  int rkValue;

  RKRecord({
    required super.row,
    required super.column,
    required this.rkValue,
    super.xfIndex,
  });

  double get value => decodeRk(rkValue);

  factory RKRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final rk = ris.readInt();
    if (ris.available > 0) ris.readRemainder();
    return RKRecord(row: r, column: c, rkValue: rk, xfIndex: xf);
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
    out.writeInt(rkValue);
  }
}

/// MULRK (0x00BD): varias celulas RK numa linha.
/// rw(2) colFirst(2) [ixfe(2) rk(4)]* colLast(2).
class MulRKRecord extends Record {
  static const int recordSid = 0x00BD;
  final int row;
  final int firstColumn;
  final List<int> xfs; // um por coluna
  final List<int> rks; // rk cru por coluna

  MulRKRecord({
    required this.row,
    required this.firstColumn,
    required this.xfs,
    required this.rks,
  });

  int get lastColumn => firstColumn + xfs.length - 1;
  int get numColumns => xfs.length;
  double valueAt(int offset) => decodeRk(rks[offset]);

  factory MulRKRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final firstCol = ris.readUShort();
    final xfs = <int>[];
    final rks = <int>[];
    // le pares [xf, rk] enquanto sobrar mais que os 2 bytes de colLast.
    while (ris.available > 2) {
      xfs.add(ris.readUShort());
      rks.add(ris.readInt());
    }
    if (ris.available >= 2) ris.readUShort(); // colLast (redundante)
    if (ris.available > 0) ris.readRemainder();
    return MulRKRecord(row: r, firstColumn: firstCol, xfs: xfs, rks: rks);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 6 + 6 * xfs.length;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(firstColumn);
    for (var i = 0; i < xfs.length; i++) {
      out.writeShort(xfs[i]);
      out.writeInt(rks[i]);
    }
    out.writeShort(lastColumn);
  }
}

/// MULBLANK (0x00BE): varias celulas em branco numa linha.
/// rw(2) colFirst(2) [ixfe(2)]* colLast(2).
class MulBlankRecord extends Record {
  static const int recordSid = 0x00BE;
  final int row;
  final int firstColumn;
  final List<int> xfs;

  MulBlankRecord({
    required this.row,
    required this.firstColumn,
    required this.xfs,
  });

  int get lastColumn => firstColumn + xfs.length - 1;
  int get numColumns => xfs.length;

  factory MulBlankRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final firstCol = ris.readUShort();
    final xfs = <int>[];
    while (ris.available > 2) {
      xfs.add(ris.readUShort());
    }
    if (ris.available >= 2) ris.readUShort(); // colLast
    if (ris.available > 0) ris.readRemainder();
    return MulBlankRecord(row: r, firstColumn: firstCol, xfs: xfs);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 6 + 2 * xfs.length;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(firstColumn);
    for (final xf in xfs) {
      out.writeShort(xf);
    }
    out.writeShort(lastColumn);
  }
}

/// LABEL (0x0204): string nao-compartilhada inline.
/// rw(2) col(2) ixfe(2) cch(2) grbit(1) rgb(cch chars).
class LabelRecord extends CellRecord {
  static const int recordSid = 0x0204;
  String value;

  LabelRecord({
    required super.row,
    required super.column,
    required this.value,
    super.xfIndex,
  });

  factory LabelRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final len = ris.readUShort();
    final str = BiffStringUtil.readUnicodeStringWithCount(ris, len);
    if (ris.available > 0) ris.readRemainder();
    return LabelRecord(row: r, column: c, value: str, xfIndex: xf);
  }

  bool get _is16Bit => value.codeUnits.any((ch) => ch > 0xFF);

  @override
  int get sid => recordSid;

  @override
  int get dataSize =>
      8 + 1 + (_is16Bit ? value.length * 2 : value.length);

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
    out.writeShort(value.length);
    BiffStringUtil.writeUnicodeStringFlagAndChars(out, value);
  }
}

/// BOOLERR (0x0205): celula com valor booleano ou de erro.
/// rw(2) col(2) ixfe(2) bBoolErr(1) fError(1) = 8 bytes.
class BoolErrRecord extends CellRecord {
  static const int recordSid = 0x0205;
  int value; // 0 ou 1 se booleano; codigo de erro se erro
  bool isError;

  BoolErrRecord({
    required super.row,
    required super.column,
    required this.value,
    required this.isError,
    super.xfIndex,
  });

  factory BoolErrRecord.boolVal({
    required int row,
    required int column,
    required bool value,
    int xfIndex = 0x000F,
  }) =>
      BoolErrRecord(
        row: row,
        column: column,
        value: value ? 1 : 0,
        isError: false,
        xfIndex: xfIndex,
      );

  factory BoolErrRecord.errorVal({
    required int row,
    required int column,
    required int errorCode,
    int xfIndex = 0x000F,
  }) =>
      BoolErrRecord(
        row: row,
        column: column,
        value: errorCode,
        isError: true,
        xfIndex: xfIndex,
      );

  factory BoolErrRecord.parse(RecordInputStream ris) {
    final r = ris.readUShort();
    final c = ris.readUShort();
    final xf = ris.readUShort();
    final val = ris.readUByte();
    final flag = ris.readUByte();
    if (ris.available > 0) ris.readRemainder();
    return BoolErrRecord(
      row: r,
      column: c,
      value: val,
      isError: flag != 0,
      xfIndex: xf,
    );
  }

  bool get booleanValue => value != 0;

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 8;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(row);
    out.writeShort(column);
    out.writeShort(xfIndex);
    out.writeByte(value);
    out.writeByte(isError ? 1 : 0);
  }
}

/// STRING (0x0207): armazena o resultado textual em cache de uma formula.
/// cch(2) grbit(1) rgb(cch chars).
class StringRecord extends Record {
  static const int recordSid = 0x0207;
  String text;

  StringRecord([this.text = '']);

  factory StringRecord.parse(RecordInputStream ris) {
    final len = ris.readUShort();
    final str = BiffStringUtil.readUnicodeStringWithCount(ris, len);
    if (ris.available > 0) ris.readRemainder();
    return StringRecord(str);
  }

  bool get _is16Bit => text.codeUnits.any((ch) => ch > 0xFF);

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 3 + (_is16Bit ? text.length * 2 : text.length);

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(text.length);
    BiffStringUtil.writeUnicodeStringFlagAndChars(out, text);
  }
}


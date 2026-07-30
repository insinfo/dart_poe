// Tokens Ptg (BIFF8, formato RPN das formulas do Excel legado .xls).
//
// Porte reduzido ("fatia 7a"-like, ver docs/08-roadmap.md secao 8.7) de
// org.apache.poi.ss.formula.ptg.*: cobre apenas o necessario para
// serializar/desserializar formulas de UMA UNICA planilha (sem referencias
// 3D entre planilhas, sem formulas compartilhadas, sem tabela de nomes
// definidos, sem constantes de array). Layouts binarios conferidos contra o
// codigo-fonte Java do POI (ver docs/relatorio no prompt da tarefa que
// originou este arquivo):
//   - Ptg.java (bit-packing sid+classe de operando)
//   - IntPtg/NumberPtg/StringPtg/BoolPtg (ScalarConstantPtg)
//   - RefPtgBase/Ref2DPtgBase (RefPtg), AreaPtgBase/Area2DPtgBase (AreaPtg)
//   - AddPtg..NotEqualPtg (ValueOperatorPtg), UnaryPlusPtg/UnaryMinusPtg/
//     PercentPtg, ParenthesisPtg (ControlPtg)
//   - FuncVarPtg (AbstractFunctionPtg)
//
// Cada token classificado (Ref/Area/FuncVar) tem, no byte real do sid, os 2
// bits mais altos codificando a "classe de operando" (REF=0x00, VALUE=0x20,
// ARRAY=0x40) — mecanismo do `OperandClassTransformer` do POI, fora do
// escopo desta fatia. Ao CODIFICAR, sempre emitimos a classe REF (0x00,
// i.e. o sid base "puro"); ao DECODIFICAR, toleramos qualquer uma das 3
// variantes (mascarando os bits altos), para tambem conseguir ler arquivos
// gerados por Excel/POI de verdade.
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../../common/io/little_endian_input.dart';
import '../../../common/io/little_endian_output.dart';

/// Classe de operando (bits altos do sid). Apenas informativo nesta fatia:
/// nunca influencia semantica, so e preservado/exposto para depuracao.
class PtgClass {
  static const int ref = 0x00;
  static const int value = 0x20;
  static const int array = 0x40;
}

/// Dado um byte de sid bruto (como aparece no arquivo), devolve o "sid base"
/// (sem os bits de classe), fiel a `Ptg.createPtg`/`Ptg.readTokens` do POI:
/// ids < 0x20 sao tokens "base" (nunca variam); ids >= 0x20 tem a classe nos
/// bits 6-5 e o id base e `(id & 0x1F) | 0x20`.
int ptgBaseSid(int rawSid) => rawSid < 0x20 ? rawSid : (rawSid & 0x1F) | 0x20;

/// Classe base de todos os tokens Ptg (BIFF8 RPN).
abstract class Ptg {
  const Ptg();

  /// Tamanho total do token em bytes (incluindo o byte de sid).
  int get size;

  /// Escreve o token (sid + payload) em [out].
  void write(LittleEndianOutput out);
}

// ---------------------------------------------------------------------------
// Literais (ScalarConstantPtg no POI): sid sempre < 0x20, nunca variam de
// classe ("isBaseToken()==true").
// ---------------------------------------------------------------------------

/// tInt (`0x1E`): inteiro 0..65535 em 2 bytes. Tamanho fixo = 3.
class IntPtg extends Ptg {
  static const int sid = 0x1E;

  final int value;
  const IntPtg(this.value);

  @override
  int get size => 3;

  @override
  void write(LittleEndianOutput out) {
    out.writeByte(sid);
    out.writeShort(value & 0xFFFF);
  }

  static IntPtg read(LittleEndianInput in_) => IntPtg(in_.readUShort());
}

/// tNum (`0x1F`): double IEEE-754 (8 bytes). Tamanho fixo = 9.
class NumberPtg extends Ptg {
  static const int sid = 0x1F;

  final double value;
  const NumberPtg(this.value);

  @override
  int get size => 9;

  @override
  void write(LittleEndianOutput out) {
    out.writeByte(sid);
    out.writeDouble(value);
  }

  static NumberPtg read(LittleEndianInput in_) => NumberPtg(in_.readDouble());
}

/// tStr (`0x17`): string com contador de 1 byte (max 255 chars) + flag de
/// codificacao (0=Latin1 comprimido, 1=UTF-16LE) + os caracteres.
class StringPtg extends Ptg {
  static const int sid = 0x17;

  /// Numero maximo de caracteres suportado (contador de 1 byte no BIFF8).
  static const int maxLength = 255;

  final String value;
  const StringPtg(this.value);

  bool get _is16Bit => value.codeUnits.any((c) => c > 0xFF);

  @override
  int get size => 3 + value.length * (_is16Bit ? 2 : 1);

  @override
  void write(LittleEndianOutput out) {
    if (value.length > maxLength) {
      throw ArgumentError(
          'StringPtg: literal de texto com ${value.length} caracteres excede '
          'o limite de $maxLength do token tStr (BIFF8, contador de 1 byte).');
    }
    out.writeByte(sid);
    out.writeByte(value.length);
    final is16 = _is16Bit;
    out.writeByte(is16 ? 1 : 0);
    if (is16) {
      for (final c in value.codeUnits) {
        out.writeShort(c);
      }
    } else {
      out.write(latin1.encode(value));
    }
  }

  static StringPtg read(LittleEndianInput in_) {
    final n = in_.readUByte();
    final flags = in_.readUByte();
    final is16 = (flags & 0x01) != 0;
    if (is16) {
      final chars = List<int>.generate(n, (_) => in_.readUShort());
      return StringPtg(String.fromCharCodes(chars));
    }
    final bytes = Uint8List(n);
    in_.readFully(bytes);
    return StringPtg(latin1.decode(bytes));
  }
}

/// tBool (`0x1D`): 1 byte, `0x01`=TRUE / `0x00`=FALSE. Tamanho fixo = 2.
class BoolPtg extends Ptg {
  static const int sid = 0x1D;

  final bool value;
  const BoolPtg(this.value);

  @override
  int get size => 2;

  @override
  void write(LittleEndianOutput out) {
    out.writeByte(sid);
    out.writeByte(value ? 1 : 0);
  }

  static BoolPtg read(LittleEndianInput in_) => BoolPtg(in_.readUByte() != 0);
}

// ---------------------------------------------------------------------------
// Referencia/intervalo de celulas (OperandPtg — classificados, mas nesta
// fatia sempre codificados/escritos com classe REF=0x00). Layout conforme
// Ref2DPtgBase/Area2DPtgBase: linha(s) sao ushort "puros"; os 2 bits altos
// do(s) campo(s) de COLUNA carregam a relatividade (bit15=row relative,
// bit14=col relative) — a "pegadinha" documentada no layout pesquisado.
// ---------------------------------------------------------------------------

int _packColField(int col, bool colRelative, bool rowRelative) {
  var v = col & 0x3FFF;
  if (colRelative) v |= 0x4000;
  if (rowRelative) v |= 0x8000;
  return v;
}

/// tRef (`0x24`, base — variantes reais no arquivo: `0x24`/`0x44`/`0x64`).
/// Referencia a uma unica celula, dentro da MESMA planilha (sem `ixti`
/// externo — 3D fora de escopo). Tamanho fixo = 5.
class RefPtg extends Ptg {
  static const int sid = 0x24;

  final int row; // 0-based
  final int col; // 0-based
  final bool rowRelative;
  final bool colRelative;

  const RefPtg(this.row, this.col, this.rowRelative, this.colRelative);

  @override
  int get size => 5;

  @override
  void write(LittleEndianOutput out) {
    out.writeByte(sid);
    out.writeShort(row & 0xFFFF);
    out.writeShort(_packColField(col, colRelative, rowRelative));
  }

  static RefPtg read(LittleEndianInput in_) {
    final r = in_.readUShort();
    final rawCol = in_.readUShort();
    return RefPtg(r, rawCol & 0x3FFF, (rawCol & 0x8000) != 0,
        (rawCol & 0x4000) != 0);
  }
}

/// tArea (`0x25`, base — variantes: `0x25`/`0x45`/`0x65`). Intervalo
/// retangular na MESMA planilha. Tamanho fixo = 9.
class AreaPtg extends Ptg {
  static const int sid = 0x25;

  final int firstRow, lastRow;
  final int firstCol, lastCol;
  final bool firstRowRelative, firstColRelative;
  final bool lastRowRelative, lastColRelative;

  const AreaPtg(
    this.firstRow,
    this.lastRow,
    this.firstCol,
    this.lastCol,
    this.firstRowRelative,
    this.firstColRelative,
    this.lastRowRelative,
    this.lastColRelative,
  );

  @override
  int get size => 9;

  @override
  void write(LittleEndianOutput out) {
    out.writeByte(sid);
    out.writeShort(firstRow & 0xFFFF);
    out.writeShort(lastRow & 0xFFFF);
    out.writeShort(_packColField(firstCol, firstColRelative, firstRowRelative));
    out.writeShort(_packColField(lastCol, lastColRelative, lastRowRelative));
  }

  static AreaPtg read(LittleEndianInput in_) {
    final r1 = in_.readUShort();
    final r2 = in_.readUShort();
    final rawC1 = in_.readUShort();
    final rawC2 = in_.readUShort();
    return AreaPtg(
      r1,
      r2,
      rawC1 & 0x3FFF,
      rawC2 & 0x3FFF,
      (rawC1 & 0x8000) != 0,
      (rawC1 & 0x4000) != 0,
      (rawC2 & 0x8000) != 0,
      (rawC2 & 0x4000) != 0,
    );
  }
}

// ---------------------------------------------------------------------------
// Operadores (ValueOperatorPtg): 1 byte fixo, sem payload, sid sempre < 0x20.
// ---------------------------------------------------------------------------

class AddPtg extends Ptg {
  static const int sid = 0x03;
  const AddPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class SubtractPtg extends Ptg {
  static const int sid = 0x04;
  const SubtractPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class MultiplyPtg extends Ptg {
  static const int sid = 0x05;
  const MultiplyPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class DividePtg extends Ptg {
  static const int sid = 0x06;
  const DividePtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class PowerPtg extends Ptg {
  static const int sid = 0x07;
  const PowerPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class ConcatPtg extends Ptg {
  static const int sid = 0x08;
  const ConcatPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class LessThanPtg extends Ptg {
  static const int sid = 0x09;
  const LessThanPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class LessEqualPtg extends Ptg {
  static const int sid = 0x0A;
  const LessEqualPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class EqualPtg extends Ptg {
  static const int sid = 0x0B;
  const EqualPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class GreaterEqualPtg extends Ptg {
  static const int sid = 0x0C;
  const GreaterEqualPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class GreaterThanPtg extends Ptg {
  static const int sid = 0x0D;
  const GreaterThanPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

class NotEqualPtg extends Ptg {
  static const int sid = 0x0E;
  const NotEqualPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

/// Unario prefixo `+x` (raramente emitido — Excel normalmente omite o `+`
/// prefixo redundante, mas o token existe e e aceito na leitura).
class UnaryPlusPtg extends Ptg {
  static const int sid = 0x12;
  const UnaryPlusPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

/// Unario prefixo `-x`.
class UnaryMinusPtg extends Ptg {
  static const int sid = 0x13;
  const UnaryMinusPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

/// Pos-fixo `x%`.
class PercentPtg extends Ptg {
  static const int sid = 0x14;
  const PercentPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

/// tParen (`0x15`, ControlPtg): token cosmetico que marca um parenteses
/// digitado pelo usuario; nao tem efeito no valor (ao decodificar, e um
/// no-op sobre a pilha). Nao e emitido por [encodeFormulaToPtgBytes] (a
/// necessidade de parenteses e recalculada por precedencia em
/// `exprToFormula`), mas e reconhecido na leitura para tolerar arquivos
/// gerados por Excel/POI de verdade.
class ParenthesisPtg extends Ptg {
  static const int sid = 0x15;
  const ParenthesisPtg();
  @override
  int get size => 1;
  @override
  void write(LittleEndianOutput out) => out.writeByte(sid);
}

// ---------------------------------------------------------------------------
// Chamada de funcao (AbstractFunctionPtg — classificado, mas sempre
// codificado nesta fatia com classe REF=0x00).
// ---------------------------------------------------------------------------

/// tFuncVar (`0x22`, base — variantes: `0x22`/`0x42`/`0x62`). So aridade
/// variavel e suportada nesta fatia (POI tambem tem `tFunc`/`FuncPtg`,
/// `0x21`, para funcoes de aridade FIXA — omitido aqui: `FuncVarPtg` cobre
/// os mesmos casos, apenas gastando 1 byte extra por chamada). Tamanho
/// fixo = 4.
class FuncVarPtg extends Ptg {
  static const int sid = 0x22;

  final int numArgs;
  final int functionIndex;

  const FuncVarPtg(this.numArgs, this.functionIndex);

  @override
  int get size => 4;

  @override
  void write(LittleEndianOutput out) {
    out.writeByte(sid);
    out.writeByte(numArgs & 0xFF);
    out.writeShort(functionIndex & 0xFFFF);
  }

  static FuncVarPtg read(LittleEndianInput in_) {
    final numArgs = in_.readUByte();
    final idx = in_.readUShort();
    return FuncVarPtg(numArgs, idx);
  }
}

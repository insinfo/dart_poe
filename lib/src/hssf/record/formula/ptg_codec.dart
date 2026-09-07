// Codec Expr <-> bytes de tokens Ptg (BIFF8 RPN), fatia reduzida de UMA
// planilha (ver ptg.dart e docs/08-roadmap.md secao 8.7). Responsavel APENAS
// pelos bytes de `rgce` (os tokens); o campo `cce` (tamanho em bytes) e
// responsabilidade de quem grava o FormulaRecord (fora deste arquivo).
//
// encodeFormulaToPtgBytes: percorre a arvore Expr em pos-ordem (exatamente
// como uma pilha de avaliacao RPN — cada operando entra na pilha antes do
// operador que o consome) e emite os tokens Ptg correspondentes.
//
// decodePtgBytesToFormula: le a sequencia de tokens com uma pilha (empilha
// operandos; ao encontrar um operador, desempilha os operandos e empilha o
// no resultante) — o inverso exato do encode. Nunca lanca excecao: qualquer
// token/estrutura fora do escopo desta fatia (refs 3D, tArray, tName,
// formulas compartilhadas, funcao desconhecida, bytes malformados) produz
// um `ErrorLit('#NAME?')` no lugar afetado (ou, se o byte stream ficar
// impossivel de re-sincronizar, no lugar da formula inteira) — fail-soft,
// para nao quebrar a leitura do arquivo inteiro.
library;

import 'dart:typed_data';

import '../../../common/io/little_endian_input.dart';
import '../../../common/io/little_endian_output.dart';
import '../../../ss/formula/ast.dart';
import 'ptg.dart';

/// Erro lancado por [encodeFormulaToPtgBytes] quando a expressao usa um
/// recurso fora do escopo desta fatia. [decodePtgBytesToFormula] NUNCA
/// lanca excecoes (ver fail-soft acima) — este tipo so aparece na direcao
/// de codificacao.
class PtgEncodeException implements Exception {
  final String message;
  const PtgEncodeException(this.message);
  @override
  String toString() => 'PtgEncodeException: $message';
}

/// Tabela de indices de funcao nativa BIFF8 (token `tFuncVar`), conferida
/// diretamente contra
/// `referencias/poi/poi/src/main/resources/.../function/functionMetadata.txt`
/// do Apache POI (gerado a partir da especificacao "Excel File Format" da
/// OpenOffice) — nao e uma tabela inventada de memoria.
///
/// Cobre apenas as funcoes que (a) tem indice BIFF8 nativo estavel nessa
/// tabela E (b) sao relevantes para o subconjunto de funcoes que
/// `lib/src/ss/formula/evaluator.dart` avalia. Varias funcoes que o
/// avaliador suporta (ex.: IFERROR, CONCAT, SUMIFS, COUNTIFS, AVERAGEIF*,
/// EDATE, EOMONTH, GCD, LCM, RANDBETWEEN) NAO existem nesta tabela porque
/// sao adicoes pos-BIFF8: no .xls binario real elas so existem via o
/// mecanismo `_xlfn.`/"future function" (registro adicional na tabela de
/// nomes/CETAB), que e explicitamente fora de escopo desta fatia (sem
/// LinkTable/tabela de nomes). Ao codificar uma dessas, [encodeFormulaToPtgBytes]
/// lanca [PtgEncodeException] em vez de gravar um indice inventado.
///
/// Ampliar esta tabela e seguro: basta adicionar entradas conferidas contra
/// o mesmo arquivo fonte (uma linha por funcao: `indice nome minParams
/// maxParams ...`).
const Map<String, int> kBuiltinFunctionIndex = {
  'COUNT': 0,
  'IF': 1,
  'ISNA': 2,
  'ISERROR': 3,
  'SUM': 4,
  'AVERAGE': 5,
  'MIN': 6,
  'MAX': 7,
  'ROW': 8,
  'COLUMN': 9,
  'NA': 10,
  'SIN': 15,
  'COS': 16,
  'TAN': 17,
  'ATAN': 18,
  'PI': 19,
  'SQRT': 20,
  'EXP': 21,
  'LN': 22,
  'LOG10': 23,
  'ABS': 24,
  'INT': 25,
  'SIGN': 26,
  'ROUND': 27,
  'INDEX': 29,
  'REPT': 30,
  'MID': 31,
  'LEN': 32,
  'VALUE': 33,
  'TRUE': 34,
  'FALSE': 35,
  'AND': 36,
  'OR': 37,
  'NOT': 38,
  'MOD': 39,
  'RAND': 63,
  'MATCH': 64,
  'DATE': 65,
  'TIME': 66,
  'DAY': 67,
  'MONTH': 68,
  'YEAR': 69,
  'WEEKDAY': 70,
  'HOUR': 71,
  'MINUTE': 72,
  'SECOND': 73,
  'NOW': 74,
  'TRANSPOSE': 83,
  'TYPE': 86,
  'ATAN2': 97,
  'ASIN': 98,
  'ACOS': 99,
  'CHOOSE': 100,
  'HLOOKUP': 101,
  'VLOOKUP': 102,
  'LOG': 109,
  'CHAR': 111,
  'LOWER': 112,
  'UPPER': 113,
  'LEFT': 115,
  'RIGHT': 116,
  'EXACT': 117,
  'TRIM': 118,
  'FIND': 124,
  'CELL': 125,
  'ISERR': 126,
  'ISTEXT': 127,
  'ISNUMBER': 128,
  'ISBLANK': 129,
  'T': 130,
  'N': 131,
  'CLEAN': 162,
  'COUNTA': 169,
  'PRODUCT': 183,
  'FACT': 184,
  'ISNONTEXT': 190,
  'STDEVP': 193,
  'VARP': 194,
  'TRUNC': 197,
  'ISLOGICAL': 198,
  'ROUNDUP': 212,
  'ROUNDDOWN': 213,
  'RANK': 216,
  'TODAY': 221,
  'MEDIAN': 227,
  'SUMPRODUCT': 228,
  'COMBIN': 276,
  'FLOOR': 285,
  'CEILING': 288,
  'LARGE': 325,
  'CONCATENATE': 336,
  'POWER': 337,
  'RADIANS': 342,
  'DEGREES': 343,
  'SUMIF': 345,
  'COUNTIF': 346,
  'COUNTBLANK': 347,
  'DATEDIF': 351,
};

final Map<int, String> _kBuiltinFunctionName = {
  for (final e in kBuiltinFunctionIndex.entries) e.value: e.key,
};

/// Sinal interno usado para abortar a decodificacao (capturado no topo de
/// [decodePtgBytesToFormula] e convertido em `ErrorLit('#NAME?')`).
class _PtgDecodeAbort implements Exception {
  const _PtgDecodeAbort();
}

/// Converte [expr] na sequencia de bytes dos tokens Ptg (RPN), SEM o campo
/// `cce` (tamanho) — quem grava o `FormulaRecord` e responsavel por
/// prefixar `cce = bytes.length` antes destes bytes.
///
/// Lanca [PtgEncodeException] se [expr] usar um recurso fora do escopo
/// desta fatia (ver [kBuiltinFunctionIndex] e comentarios abaixo).
Uint8List encodeFormulaToPtgBytes(Expr expr) {
  final tokens = _lower(expr);
  var total = 0;
  for (final t in tokens) {
    total += t.size;
  }
  final buf = Uint8List(total);
  final out = LittleEndianByteArrayOutputStream(buf);
  for (final t in tokens) {
    t.write(out);
  }
  return buf;
}

/// Reconstitui a arvore [Expr] a partir dos bytes de tokens Ptg (RPN) —
/// o inverso de [encodeFormulaToPtgBytes]. Nunca lanca excecao: construcoes
/// fora do escopo desta fatia (refs 3D, formulas compartilhadas, tabela de
/// nomes, funcao desconhecida, bytes malformados/truncados) produzem
/// `ErrorLit('#NAME?')` em vez de propagar um erro.
Expr decodePtgBytesToFormula(Uint8List bytes) {
  try {
    final in_ = LittleEndianByteArrayInputStream(bytes);
    final stack = <Expr>[];
    while (in_.available > 0) {
      final rawSid = in_.readUByte();
      final baseSid = ptgBaseSid(rawSid);
      switch (baseSid) {
        case IntPtg.sid:
          stack.add(NumberLit(in_.readUShort().toDouble()));
        case NumberPtg.sid:
          stack.add(NumberLit(in_.readDouble()));
        case StringPtg.sid:
          stack.add(StringLit(StringPtg.read(in_).value));
        case BoolPtg.sid:
          stack.add(BoolLit(in_.readUByte() != 0));
        case AddPtg.sid:
          _pushBinary(stack, '+');
        case SubtractPtg.sid:
          _pushBinary(stack, '-');
        case MultiplyPtg.sid:
          _pushBinary(stack, '*');
        case DividePtg.sid:
          _pushBinary(stack, '/');
        case PowerPtg.sid:
          _pushBinary(stack, '^');
        case ConcatPtg.sid:
          _pushBinary(stack, '&');
        case LessThanPtg.sid:
          _pushBinary(stack, '<');
        case LessEqualPtg.sid:
          _pushBinary(stack, '<=');
        case EqualPtg.sid:
          _pushBinary(stack, '=');
        case GreaterEqualPtg.sid:
          _pushBinary(stack, '>=');
        case GreaterThanPtg.sid:
          _pushBinary(stack, '>');
        case NotEqualPtg.sid:
          _pushBinary(stack, '<>');
        case UnaryPlusPtg.sid:
          _pushUnary(stack, '+');
        case UnaryMinusPtg.sid:
          _pushUnary(stack, '-');
        case PercentPtg.sid:
          _pushUnary(stack, '%');
        case ParenthesisPtg.sid:
          break; // token cosmetico: no-op sobre a pilha.
        case RefPtg.sid:
          final r = in_.readUShort();
          final rawCol = in_.readUShort();
          stack.add(RefExpr(
            null,
            r,
            rawCol & 0x3FFF,
            (rawCol & 0x8000) == 0,
            (rawCol & 0x4000) == 0,
          ));
        case AreaPtg.sid:
          final r1 = in_.readUShort();
          final r2 = in_.readUShort();
          final rawC1 = in_.readUShort();
          final rawC2 = in_.readUShort();
          stack.add(RangeExpr(
            null,
            r1,
            rawC1 & 0x3FFF,
            r2,
            rawC2 & 0x3FFF,
            (rawC1 & 0x8000) == 0,
            (rawC1 & 0x4000) == 0,
            (rawC2 & 0x8000) == 0,
            (rawC2 & 0x4000) == 0,
          ));
        case FuncVarPtg.sid:
          final numArgs = in_.readUByte();
          final funcIdx = in_.readUShort();
          if (numArgs > stack.length) throw const _PtgDecodeAbort();
          final args = <Expr>[];
          for (var i = 0; i < numArgs; i++) {
            args.insert(0, stack.removeLast());
          }
          final name = _kBuiltinFunctionName[funcIdx];
          stack.add(name != null ? FuncCall(name, args) : const ErrorLit('#NAME?'));
        default:
          // Token desconhecido/fora de escopo (ex.: tRef3d/tArea3d, tArray,
          // tName, tExp de formula compartilhada, funcoes de aridade fixa
          // tFunc...). Sem saber o tamanho real do token nao ha como
          // continuar lendo os bytes seguintes com seguranca, entao
          // abortamos a formula inteira (fail-soft: vira um unico
          // ErrorLit, nunca uma excecao — ver captura abaixo).
          throw const _PtgDecodeAbort();
      }
    }
    if (stack.length != 1) throw const _PtgDecodeAbort();
    return stack.single;
  } catch (_) {
    return const ErrorLit('#NAME?');
  }
}

void _pushBinary(List<Expr> stack, String op) {
  final right = stack.removeLast();
  final left = stack.removeLast();
  stack.add(BinaryExpr(op, left, right));
}

void _pushUnary(List<Expr> stack, String op) {
  final operand = stack.removeLast();
  stack.add(UnaryExpr(op, operand));
}

Ptg _binaryOpToken(String op) => switch (op) {
      '+' => const AddPtg(),
      '-' => const SubtractPtg(),
      '*' => const MultiplyPtg(),
      '/' => const DividePtg(),
      '^' => const PowerPtg(),
      '&' => const ConcatPtg(),
      '<' => const LessThanPtg(),
      '<=' => const LessEqualPtg(),
      '=' => const EqualPtg(),
      '>=' => const GreaterEqualPtg(),
      '>' => const GreaterThanPtg(),
      '<>' => const NotEqualPtg(),
      _ => throw PtgEncodeException('Operador binario desconhecido "$op".'),
    };

/// Converte [e] em tokens Ptg, em pos-ordem (RPN): primeiro os tokens dos
/// filhos (operandos), so entao o token do proprio no (operador/funcao) —
/// exatamente a travessia que `ParseNode.toTokenArray` faz no POI.
List<Ptg> _lower(Expr e) {
  switch (e) {
    case NumberLit(:final value):
      if (!value.isNaN &&
          !value.isInfinite &&
          value >= 0 &&
          value <= 65535 &&
          value == value.truncateToDouble()) {
        return [IntPtg(value.toInt())];
      }
      return [NumberPtg(value)];
    case StringLit(:final value):
      return [StringPtg(value)];
    case BoolLit(:final value):
      return [BoolPtg(value)];
    case ErrorLit(:final code):
      throw PtgEncodeException(
          'Literal de erro "$code" nao suportado na codificacao Ptg nesta '
          'fatia (token tErr fora de escopo).');
    case RefExpr(:final sheet, :final row, :final col, :final absRow, :final absCol):
      if (sheet != null) {
        throw PtgEncodeException(
            'Referencia qualificada por planilha ("$sheet!...") requer '
            'tRef3d + tabela ExternSheet, fora do escopo desta fatia '
            '(apenas referencias dentro da mesma planilha).');
      }
      return [RefPtg(row, col, !absRow, !absCol)];
    case RangeExpr(
        :final sheet,
        :final r1,
        :final c1,
        :final r2,
        :final c2,
        :final absR1,
        :final absC1,
        :final absR2,
        :final absC2
      ):
      if (sheet != null) {
        throw PtgEncodeException(
            'Intervalo qualificado por planilha ("$sheet!...") requer '
            'tArea3d + tabela ExternSheet, fora do escopo desta fatia '
            '(apenas intervalos dentro da mesma planilha).');
      }
      return [AreaPtg(r1, r2, c1, c2, !absR1, !absC1, !absR2, !absC2)];
    case UnaryExpr(:final op, :final operand):
      final operandTokens = _lower(operand);
      final opToken = switch (op) {
        '-' => const UnaryMinusPtg(),
        '+' => const UnaryPlusPtg(),
        '%' => const PercentPtg(),
        _ => throw PtgEncodeException('Operador unario desconhecido "$op".'),
      };
      return [...operandTokens, opToken];
    case BinaryExpr(:final op, :final left, :final right):
      final l = _lower(left);
      final r = _lower(right);
      return [...l, ...r, _binaryOpToken(op)];
    case FuncCall(:final name, :final args):
      final idx = kBuiltinFunctionIndex[name];
      if (idx == null) {
        throw PtgEncodeException(
            'Funcao "$name" nao esta na tabela de funcoes nativas BIFF8 '
            'suportada nesta fatia (kBuiltinFunctionIndex); funcoes '
            'desconhecidas/definidas pelo usuario ou "future functions" '
            '(_xlfn.*) precisariam do mecanismo CETAB/add-in (LinkTable), '
            'fora de escopo.');
      }
      if (args.length > 255) {
        throw PtgEncodeException(
            'Funcao "$name" com ${args.length} argumentos excede o limite '
            'de 255 do token tFuncVar.');
      }
      final argTokens = <Ptg>[];
      for (final a in args) {
        argTokens.addAll(_lower(a));
      }
      return [...argTokens, FuncVarPtg(args.length, idx)];
    case StructuredRefExpr():
      throw PtgEncodeException(
          'Referencias estruturadas de tabela sao exclusivas do formato OOXML (.xlsx) '
          'e nao sao suportadas no BIFF8 legado (.xls).');
    case NameExpr():
      throw PtgEncodeException(
          'Nomes e variaveis definidos nao suportados no BIFF8 legado (.xls).');
  }
}

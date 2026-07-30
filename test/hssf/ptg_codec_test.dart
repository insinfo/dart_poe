// Round-trip: parseFormula -> encodeFormulaToPtgBytes -> decodePtgBytesToFormula
// -> exprToFormula deve reproduzir o texto original (fatia reduzida de UMA
// planilha, ver lib/src/hssf/record/formula/ptg_codec.dart).
import 'dart:typed_data';

import 'package:poe/src/hssf/record/formula/ptg.dart';
import 'package:poe/src/hssf/record/formula/ptg_codec.dart';
import 'package:poe/src/ss/formula/ast.dart';
import 'package:poe/src/ss/formula/parser.dart';
import 'package:test/test.dart';

/// Roda o round-trip completo e devolve o texto reconstituido.
String roundTrip(String formula) {
  final expr = parseFormula(formula);
  final bytes = encodeFormulaToPtgBytes(expr);
  final decoded = decodePtgBytesToFormula(bytes);
  return exprToFormula(decoded);
}

void main() {
  group('ptg_codec: round-trip texto -> Ptg -> texto', () {
    test('numero literal (inteiro pequeno -> IntPtg)', () {
      expect(roundTrip('42'), '42');
    });

    test('numero literal (fracionario -> NumberPtg)', () {
      expect(roundTrip('3.5'), '3.5');
    });

    test('numero literal grande (> 65535 -> NumberPtg)', () {
      expect(roundTrip('100000'), '100000');
    });

    test('referencia simples relativa (A1)', () {
      expect(roundTrip('A1'), 'A1');
    });

    test('referencia absoluta (\$B\$3)', () {
      expect(roundTrip(r'$B$3'), r'$B$3');
    });

    test('referencia mista (B\$3 e \$B3)', () {
      expect(roundTrip(r'B$3'), r'B$3');
      expect(roundTrip(r'$B3'), r'$B3');
    });

    test('intervalo (A1:C10)', () {
      expect(roundTrip('A1:C10'), 'A1:C10');
    });

    test('intervalo com ancoras (\$A\$1:\$C\$10)', () {
      expect(roundTrip(r'$A$1:$C$10'), r'$A$1:$C$10');
    });

    test('operadores aritmeticos (A1+B1*2)', () {
      expect(roundTrip('A1+B1*2'), 'A1+B1*2');
    });

    test('precedencia com parenteses ((A1+B1)*2)', () {
      expect(roundTrip('(A1+B1)*2'), '(A1+B1)*2');
    });

    test('potencia e concatenacao (A1^2&"x")', () {
      expect(roundTrip('A1^2&"x"'), 'A1^2&"x"');
    });

    test('unario negativo e percentual (-A1, A1%)', () {
      expect(roundTrip('-A1'), '-A1');
      expect(roundTrip('A1%'), 'A1%');
    });

    test('funcao simples (SUM(A1:A10))', () {
      expect(roundTrip('SUM(A1:A10)'), 'SUM(A1:A10)');
    });

    test('funcao com multiplos argumentos (IF(A1>B1,1,2))', () {
      expect(roundTrip('IF(A1>B1,1,2)'), 'IF(A1>B1,1,2)');
    });

    test('comparacao (A1>B1)', () {
      expect(roundTrip('A1>B1'), 'A1>B1');
    });

    test('todos os operadores de comparacao', () {
      for (final op in ['=', '<>', '<', '<=', '>', '>=']) {
        expect(roundTrip('A1${op}B1'), 'A1${op}B1');
      }
    });

    test('string literal com aspas escapadas', () {
      expect(roundTrip('"a""b"'), '"a""b"');
    });

    test('booleanos (literais BoolLit, nao chamadas de funcao)', () {
      expect(roundTrip('TRUE'), 'TRUE');
      expect(roundTrip('FALSE'), 'FALSE');
    });

    test('funcao aninhada (SUM(A1:A10)+AVERAGE(B1:B10))', () {
      expect(roundTrip('SUM(A1:A10)+AVERAGE(B1:B10)'),
          'SUM(A1:A10)+AVERAGE(B1:B10)');
    });
  });

  group('encodeFormulaToPtgBytes: erros documentados (fora de escopo)', () {
    test('referencia 3D (outra planilha) lanca PtgEncodeException', () {
      final expr = parseFormula('Sheet2!A1');
      expect(() => encodeFormulaToPtgBytes(expr),
          throwsA(isA<PtgEncodeException>()));
    });

    test('intervalo 3D lanca PtgEncodeException', () {
      final expr = parseFormula('Sheet2!A1:B2');
      expect(() => encodeFormulaToPtgBytes(expr),
          throwsA(isA<PtgEncodeException>()));
    });

    test('funcao desconhecida/nao mapeada lanca PtgEncodeException', () {
      final expr = parseFormula('IFERROR(A1,0)');
      expect(() => encodeFormulaToPtgBytes(expr),
          throwsA(isA<PtgEncodeException>()));
    });
  });

  group('decodePtgBytesToFormula: fail-soft', () {
    test('sid desconhecido no meio do stream vira ErrorLit(#NAME?)', () {
      // 0xFF nao corresponde a nenhum token conhecido nesta fatia.
      final bytes = Uint8List.fromList([0xFF]);
      final decoded = decodePtgBytesToFormula(bytes);
      expect(decoded, isA<ErrorLit>());
      expect((decoded as ErrorLit).code, '#NAME?');
    });

    test('stream vazio (pilha final != 1 elemento) vira ErrorLit(#NAME?)', () {
      final decoded = decodePtgBytesToFormula(Uint8List.fromList(const []));
      expect(decoded, isA<ErrorLit>());
    });

    test('funcao com indice fora da tabela vira ErrorLit(#NAME?) localizado',
        () {
      // tInt(1) tFuncVar(numArgs=1, indice=9999 - inexistente)
      final bytes = Uint8List.fromList([
        IntPtg.sid, 1, 0, // IntPtg(1)
        FuncVarPtg.sid, 1, 0x0F, 0x27, // FuncVarPtg(numArgs=1, idx=9999)
      ]);
      final decoded = decodePtgBytesToFormula(bytes);
      expect(decoded, isA<ErrorLit>());
      expect((decoded as ErrorLit).code, '#NAME?');
    });
  });
}

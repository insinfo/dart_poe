// Valores do avaliador de formulas (escalares + intervalo 2D).
library;

sealed class EvalValue {
  const EvalValue();
}

class NumVal extends EvalValue {
  final double value;
  const NumVal(this.value);
}

class StrVal extends EvalValue {
  final String value;
  const StrVal(this.value);
}

class BoolVal extends EvalValue {
  final bool value;
  const BoolVal(this.value);
}

class ErrVal extends EvalValue {
  final String code; // '#DIV/0!', '#VALUE!', ...
  const ErrVal(this.code);
}

class BlankVal extends EvalValue {
  const BlankVal();
}

/// Intervalo retangular de escalares (linhas x colunas).
class RangeVal extends EvalValue {
  final List<List<EvalValue>> rows;
  const RangeVal(this.rows);
}

/// Excecao interna para propagacao de erro do Excel.
class FormulaError implements Exception {
  final String code;
  const FormulaError(this.code);
}

/// Contexto que resolve o valor (ja avaliado) de uma celula.
abstract class FormulaContext {
  /// Escalar de uma celula: NumVal/StrVal/BoolVal/ErrVal/BlankVal.
  /// [sheet] null = planilha corrente do avaliador.
  EvalValue resolveCell(String? sheet, int row, int col);

  /// Resolve uma referência estruturada de tabela do Excel (ex: Tabela1[Coluna], [@Coluna]).
  EvalValue resolveStructuredReference(
    String? tableName,
    String column, {
    bool isThisRow = false,
    String? specialSection,
  }) =>
      const ErrVal('#NAME?');
}

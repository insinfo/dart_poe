// Parser descendente recursivo de formulas (canonico en-US: ',' separa
// argumentos, '.' e o ponto decimal). Adaptado de
// xlsx_editor/lib/src/formula/parser.dart (Dart puro). Precedencia (Excel):
// comparacoes < & < + - < * / < ^ < unario -/+ < % pos-fixo.
library;

import 'ast.dart';
import 'ref_util.dart';
import 'tokenizer.dart';

class FormulaParseException implements Exception {
  final String message;
  final int position;
  const FormulaParseException(this.message, this.position);

  @override
  String toString() => 'FormulaParseException($position): $message';
}

/// Interpreta [src] (formula SEM o '=' inicial) e devolve a AST.
Expr parseFormula(String src) {
  List<Token> tokens;
  try {
    tokens = tokenize(src);
  } on FormatException catch (e) {
    throw FormulaParseException(e.message, e.offset ?? 0);
  }
  final parser = _Parser(src, tokens);
  final expr = parser.parseExpr();
  parser.expectEnd();
  return expr;
}

class _Parser {
  final String src;
  final List<Token> tokens;
  int _i = 0;

  _Parser(this.src, this.tokens);

  Token? get _peek => _i < tokens.length ? tokens[_i] : null;
  Token? get _peekNext => _i + 1 < tokens.length ? tokens[_i + 1] : null;
  Token _next() => tokens[_i++];

  Never _fail(String message, [int? pos]) =>
      throw FormulaParseException(message, pos ?? _peek?.pos ?? src.length);

  bool _isOp(Token? t, List<String> ops) =>
      t != null && t.kind == TokenKind.op && ops.contains(t.text);

  void expectEnd() {
    if (_i != tokens.length) _fail('Token inesperado `${_peek!.text}`');
  }

  Expr parseExpr() => _parseComparison();

  Expr _parseComparison() {
    var left = _parseConcat();
    while (_isOp(_peek, const ['=', '<>', '<', '<=', '>', '>='])) {
      final op = _next().text;
      left = BinaryExpr(op, left, _parseConcat());
    }
    return left;
  }

  Expr _parseConcat() {
    var left = _parseAdditive();
    while (_isOp(_peek, const ['&'])) {
      _next();
      left = BinaryExpr('&', left, _parseAdditive());
    }
    return left;
  }

  Expr _parseAdditive() {
    var left = _parseMultiplicative();
    while (_isOp(_peek, const ['+', '-'])) {
      final op = _next().text;
      left = BinaryExpr(op, left, _parseMultiplicative());
    }
    return left;
  }

  Expr _parseMultiplicative() {
    var left = _parsePower();
    while (_isOp(_peek, const ['*', '/'])) {
      final op = _next().text;
      left = BinaryExpr(op, left, _parsePower());
    }
    return left;
  }

  Expr _parsePower() {
    var left = _parseUnary();
    while (_isOp(_peek, const ['^'])) {
      _next();
      left = BinaryExpr('^', left, _parseUnary());
    }
    return left;
  }

  Expr _parseUnary() {
    if (_isOp(_peek, const ['-', '+'])) {
      final op = _next().text;
      return UnaryExpr(op, _parseUnary());
    }
    return _parsePostfix();
  }

  Expr _parsePostfix() {
    var e = _parsePrimary();
    while (_isOp(_peek, const ['%'])) {
      _next();
      e = UnaryExpr('%', e);
    }
    return e;
  }

  Expr _parsePrimary() {
    final t = _peek;
    if (t == null) _fail('Fim inesperado da formula');
    switch (t.kind) {
      case TokenKind.number:
        _next();
        final v = double.tryParse(t.text);
        if (v == null) _fail('Numero invalido `${t.text}`', t.pos);
        return NumberLit(v);
      case TokenKind.string:
        _next();
        final inner = t.text.substring(1, t.text.length - 1);
        return StringLit(inner.replaceAll('""', '"'));
      case TokenKind.error:
        _next();
        return ErrorLit(t.text);
      case TokenKind.lparen:
        _next();
        final e = parseExpr();
        if (_peek == null || _peek!.kind != TokenKind.rparen) {
          _fail('Esperado `)`');
        }
        _next();
        return e;
      case TokenKind.quotedSheet:
        _next();
        final inner = t.text.substring(1, t.text.length - 1);
        final sheet = inner.replaceAll("''", "'");
        return _parseSheetRef(sheet, t.pos);
      case TokenKind.name:
        if (_peekNext?.kind == TokenKind.bang) {
          final sheetTok = _next();
          return _parseSheetRef(sheetTok.text, sheetTok.pos);
        }
        if (_peekNext?.kind == TokenKind.lparen) {
          return _parseFuncCall();
        }
        _next();
        final upper = t.text.toUpperCase();
        if (upper == 'TRUE') return const BoolLit(true);
        if (upper == 'FALSE') return const BoolLit(false);
        final ref = tryParseA1(t.text);
        if (ref == null) {
          return NameExpr(t.text);
        }
        return _maybeRange(null, ref);
      case TokenKind.structuredRef:
        _next();
        return _parseStructuredRef(t.text);
      default:
        _fail('Token inesperado `${t.text}`', t.pos);
    }
  }

  StructuredRefExpr _parseStructuredRef(String text) {
    final bracketIdx = text.indexOf('[');
    if (bracketIdx == -1) return const StructuredRefExpr(column: '');
    final tableName =
        bracketIdx > 0 ? text.substring(0, bracketIdx).trim() : null;
    final inside = text.substring(bracketIdx + 1, text.length - 1).trim();

    String? specialSection;
    var isThisRow = false;
    var col = inside;

    if (inside.contains('],[')) {
      final parts = inside
          .split('],[')
          .map((p) => p.replaceAll('[', '').replaceAll(']', '').trim())
          .toList();
      for (final p in parts) {
        if (p.startsWith('#')) {
          specialSection = p;
        } else if (p.startsWith('@')) {
          isThisRow = true;
          col = p.substring(1).trim();
        } else {
          col = p;
        }
      }
    } else {
      if (inside.startsWith('@')) {
        isThisRow = true;
        col = inside.substring(1).trim();
      } else if (inside.startsWith('#')) {
        specialSection = inside;
        col = '';
      }
      if (col.startsWith('[') && col.endsWith(']')) {
        col = col.substring(1, col.length - 1).trim();
      }
    }

    return StructuredRefExpr(
      tableName: tableName,
      column: col,
      isThisRow: isThisRow,
      specialSection: specialSection,
    );
  }

  Expr _parseSheetRef(String sheet, int pos) {
    if (_peek?.kind != TokenKind.bang) _fail('Esperado `!`', pos);
    _next();
    final t = _peek;
    if (t == null || t.kind != TokenKind.name) {
      _fail('Esperada referencia apos `!`');
    }
    final ref = tryParseA1(t.text);
    if (ref == null) _fail('Referencia invalida `${t.text}`', t.pos);
    _next();
    return _maybeRange(sheet, ref);
  }

  Expr _maybeRange(String? sheet, RefParts a) {
    if (_peek?.kind == TokenKind.colon) {
      _next();
      final t = _peek;
      final b =
          t != null && t.kind == TokenKind.name ? tryParseA1(t.text) : null;
      if (b == null) _fail('Referencia invalida apos `:`');
      _next();
      return RangeExpr(sheet, a.row, a.col, b.row, b.col, a.absRow, a.absCol,
          b.absRow, b.absCol);
    }
    return RefExpr(sheet, a.row, a.col, a.absRow, a.absCol);
  }

  Expr _parseFuncCall() {
    final nameTok = _next();
    _next(); // '('
    final name = nameTok.text.toUpperCase();
    final args = <Expr>[];
    if (_peek?.kind == TokenKind.rparen) {
      _next();
      return FuncCall(name, args);
    }
    while (true) {
      if (_peek?.kind == TokenKind.argSep || _peek?.kind == TokenKind.rparen) {
        args.add(const NumberLit(0));
      } else {
        args.add(parseExpr());
      }
      final t = _peek;
      if (t == null) _fail('Esperado `)` em $name(...)');
      if (t.kind == TokenKind.argSep) {
        _next();
        continue;
      }
      if (t.kind == TokenKind.rparen) {
        _next();
        return FuncCall(name, args);
      }
      _fail('Token inesperado `${t.text}` em $name(...)', t.pos);
    }
  }
}

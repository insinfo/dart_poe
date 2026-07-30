// Avaliador de formulas sobre o modelo do poe. Coercao de tipos e propagacao de
// erro no espirito do OperandResolver do POI (docs/03-mapa-poi.md §3.4).
// Primeira leva de funcoes; as 157 do POI entram por demanda.
library;

import 'dart:math' as math;

import '../usermodel/date_util.dart';
import 'ast.dart';
import 'eval_value.dart';
import 'parser.dart';

class FormulaEvaluator {
  final FormulaContext context;
  FormulaEvaluator(this.context);

  /// Avalia a string [formula] (sem '=') no contexto da planilha corrente.
  EvalValue evaluateString(String formula) {
    try {
      return _eval(parseFormula(formula));
    } on FormulaError catch (e) {
      return ErrVal(e.code);
    }
  }

  /// Avalia uma AST ja parseada.
  EvalValue evaluate(Expr expr) {
    try {
      return _eval(expr);
    } on FormulaError catch (e) {
      return ErrVal(e.code);
    }
  }

  EvalValue _eval(Expr e) {
    switch (e) {
      case NumberLit(:final value):
        return NumVal(value);
      case StringLit(:final value):
        return StrVal(value);
      case BoolLit(:final value):
        return BoolVal(value);
      case ErrorLit(:final code):
        throw FormulaError(code);
      case RefExpr():
        return context.resolveCell(e.sheet, e.row, e.col);
      case RangeExpr():
        return _evalRange(e);
      case UnaryExpr(:final op, :final operand):
        return _unary(op, operand);
      case BinaryExpr(:final op, :final left, :final right):
        return _binary(op, left, right);
      case FuncCall(:final name, :final args):
        return _func(name, args);
    }
  }

  RangeVal _evalRange(RangeExpr e) {
    final r1 = math.min(e.r1, e.r2), r2 = math.max(e.r1, e.r2);
    final c1 = math.min(e.c1, e.c2), c2 = math.max(e.c1, e.c2);
    final rows = <List<EvalValue>>[];
    for (var r = r1; r <= r2; r++) {
      final row = <EvalValue>[];
      for (var c = c1; c <= c2; c++) {
        row.add(context.resolveCell(e.sheet, r, c));
      }
      rows.add(row);
    }
    return RangeVal(rows);
  }

  // ---- operadores ----

  EvalValue _unary(String op, Expr operand) {
    final v = _eval(operand);
    switch (op) {
      case '-':
        return NumVal(-_asNumber(v));
      case '+':
        return NumVal(_asNumber(v));
      case '%':
        return NumVal(_asNumber(v) / 100);
      default:
        throw const FormulaError('#VALUE!');
    }
  }

  EvalValue _binary(String op, Expr le, Expr re) {
    if (op == '&') {
      return StrVal(_asString(_eval(le)) + _asString(_eval(re)));
    }
    final l = _eval(le);
    final r = _eval(re);
    switch (op) {
      case '+':
        return NumVal(_asNumber(l) + _asNumber(r));
      case '-':
        return NumVal(_asNumber(l) - _asNumber(r));
      case '*':
        return NumVal(_asNumber(l) * _asNumber(r));
      case '/':
        final d = _asNumber(r);
        if (d == 0) throw const FormulaError('#DIV/0!');
        return NumVal(_asNumber(l) / d);
      case '^':
        return NumVal(math.pow(_asNumber(l), _asNumber(r)).toDouble());
      case '=':
        return BoolVal(_compare(l, r) == 0);
      case '<>':
        return BoolVal(_compare(l, r) != 0);
      case '<':
        return BoolVal(_compare(l, r) < 0);
      case '<=':
        return BoolVal(_compare(l, r) <= 0);
      case '>':
        return BoolVal(_compare(l, r) > 0);
      case '>=':
        return BoolVal(_compare(l, r) >= 0);
      default:
        throw const FormulaError('#VALUE!');
    }
  }

  /// Comparacao no estilo Excel: numeros por valor; senao texto (case-insens.).
  int _compare(EvalValue a, EvalValue b) {
    final an = _tryNumber(a);
    final bn = _tryNumber(b);
    if (an != null && bn != null) return an.compareTo(bn);
    final as = _asString(a).toUpperCase();
    final bs = _asString(b).toUpperCase();
    return as.compareTo(bs);
  }

  // ---- coercao (OperandResolver-like) ----

  double _asNumber(EvalValue v) {
    switch (v) {
      case NumVal(:final value):
        return value;
      case BoolVal(:final value):
        return value ? 1 : 0;
      case BlankVal():
        return 0;
      case StrVal(:final value):
        final t = value.trim();
        if (t.isEmpty) return 0;
        final n = double.tryParse(t);
        if (n == null) throw const FormulaError('#VALUE!');
        return n;
      case ErrVal(:final code):
        throw FormulaError(code);
      case RangeVal():
        final s = _single(v);
        return _asNumber(s);
    }
  }

  double? _tryNumber(EvalValue v) {
    try {
      if (v is StrVal && double.tryParse(v.value.trim()) == null) return null;
      if (v is BlankVal) return 0;
      return _asNumber(v);
    } on FormulaError {
      return null;
    }
  }

  String _asString(EvalValue v) {
    switch (v) {
      case StrVal(:final value):
        return value;
      case NumVal(:final value):
        return formatNumber(value);
      case BoolVal(:final value):
        return value ? 'TRUE' : 'FALSE';
      case BlankVal():
        return '';
      case ErrVal(:final code):
        throw FormulaError(code);
      case RangeVal():
        return _asString(_single(v));
    }
  }

  bool _asBool(EvalValue v) {
    switch (v) {
      case BoolVal(:final value):
        return value;
      case NumVal(:final value):
        return value != 0;
      case BlankVal():
        return false;
      case StrVal(:final value):
        final u = value.toUpperCase();
        if (u == 'TRUE') return true;
        if (u == 'FALSE') return false;
        throw const FormulaError('#VALUE!');
      case ErrVal(:final code):
        throw FormulaError(code);
      case RangeVal():
        return _asBool(_single(v));
    }
  }

  EvalValue _single(RangeVal r) {
    if (r.rows.length == 1 && r.rows[0].length == 1) return r.rows[0][0];
    throw const FormulaError('#VALUE!');
  }

  /// Achata um valor em escalares (para agregacoes). Ranges: todos as celulas.
  List<EvalValue> _flatten(EvalValue v) {
    if (v is RangeVal) {
      final out = <EvalValue>[];
      for (final row in v.rows) {
        out.addAll(row);
      }
      return out;
    }
    return [v];
  }

  /// Numeros de uma lista de args (ranges: so celulas numericas; escalares:
  /// coeragidos, texto/bool conforme Excel).
  List<double> _numbersFromArgs(List<Expr> args) {
    final nums = <double>[];
    for (final a in args) {
      final v = _eval(a);
      if (v is RangeVal) {
        for (final cell in _flatten(v)) {
          if (cell is NumVal) nums.add(cell.value);
          if (cell is ErrVal) throw FormulaError(cell.code);
          // texto/blank/bool em range sao ignorados (Excel SUM)
        }
      } else {
        nums.add(_asNumber(v));
      }
    }
    return nums;
  }

  // ---- funcoes ----

  EvalValue _func(String name, List<Expr> args) {
    switch (name) {
      case 'SUM':
        return NumVal(_numbersFromArgs(args).fold(0.0, (a, b) => a + b));
      case 'PRODUCT':
        final ns = _numbersFromArgs(args);
        return NumVal(ns.fold(1.0, (a, b) => a * b));
      case 'AVERAGE':
        final ns = _numbersFromArgs(args);
        if (ns.isEmpty) throw const FormulaError('#DIV/0!');
        return NumVal(ns.reduce((a, b) => a + b) / ns.length);
      case 'MIN':
        final ns = _numbersFromArgs(args);
        return NumVal(ns.isEmpty ? 0 : ns.reduce(math.min));
      case 'MAX':
        final ns = _numbersFromArgs(args);
        return NumVal(ns.isEmpty ? 0 : ns.reduce(math.max));
      case 'COUNT':
        return NumVal(_numbersFromArgs(args).length.toDouble());
      case 'COUNTA':
        var n = 0;
        for (final a in args) {
          for (final cell in _flatten(_eval(a))) {
            if (cell is! BlankVal) n++;
          }
        }
        return NumVal(n.toDouble());
      case 'ABS':
        return NumVal(_asNumber(_eval(_arg(args, 0))).abs());
      case 'INT':
        return NumVal(_asNumber(_eval(_arg(args, 0))).floorToDouble());
      case 'MOD':
        final a = _asNumber(_eval(_arg(args, 0)));
        final b = _asNumber(_eval(_arg(args, 1)));
        if (b == 0) throw const FormulaError('#DIV/0!');
        return NumVal(a - b * (a / b).floorToDouble());
      case 'SQRT':
        final v = _asNumber(_eval(_arg(args, 0)));
        if (v < 0) throw const FormulaError('#NUM!');
        return NumVal(math.sqrt(v));
      case 'POWER':
        return NumVal(math
            .pow(_asNumber(_eval(_arg(args, 0))), _asNumber(_eval(_arg(args, 1))))
            .toDouble());
      case 'ROUND':
        return NumVal(_round(_asNumber(_eval(_arg(args, 0))),
            _asNumber(_eval(_arg(args, 1))).toInt()));
      case 'ROUNDUP':
        return NumVal(_roundDir(_asNumber(_eval(_arg(args, 0))),
            _asNumber(_eval(_arg(args, 1))).toInt(), up: true));
      case 'ROUNDDOWN':
        return NumVal(_roundDir(_asNumber(_eval(_arg(args, 0))),
            _asNumber(_eval(_arg(args, 1))).toInt(), up: false));
      case 'IF':
        final cond = _asBool(_eval(_arg(args, 0)));
        if (cond) return _eval(_arg(args, 1));
        return args.length >= 3 ? _eval(args[2]) : const BoolVal(false);
      case 'IFERROR':
        try {
          final v = _eval(_arg(args, 0));
          if (v is ErrVal) return _eval(_arg(args, 1));
          return v;
        } on FormulaError {
          return _eval(_arg(args, 1));
        }
      case 'AND':
        for (final a in args) {
          for (final cell in _flatten(_eval(a))) {
            if (cell is BlankVal) continue;
            if (!_asBool(cell)) return const BoolVal(false);
          }
        }
        return const BoolVal(true);
      case 'OR':
        for (final a in args) {
          for (final cell in _flatten(_eval(a))) {
            if (cell is BlankVal) continue;
            if (_asBool(cell)) return const BoolVal(true);
          }
        }
        return const BoolVal(false);
      case 'NOT':
        return BoolVal(!_asBool(_eval(_arg(args, 0))));
      case 'TRUE':
        return const BoolVal(true);
      case 'FALSE':
        return const BoolVal(false);
      case 'CONCATENATE':
      case 'CONCAT':
        final sb = StringBuffer();
        for (final a in args) {
          final v = _eval(a);
          if (v is RangeVal) {
            for (final cell in _flatten(v)) {
              sb.write(_asString(cell));
            }
          } else {
            sb.write(_asString(v));
          }
        }
        return StrVal(sb.toString());
      case 'LEN':
        return NumVal(_asString(_eval(_arg(args, 0))).length.toDouble());
      case 'LEFT':
        final s = _asString(_eval(_arg(args, 0)));
        final n = args.length >= 2 ? _asNumber(_eval(args[1])).toInt() : 1;
        return StrVal(s.substring(0, math.min(n, s.length)));
      case 'RIGHT':
        final s = _asString(_eval(_arg(args, 0)));
        final n = args.length >= 2 ? _asNumber(_eval(args[1])).toInt() : 1;
        return StrVal(s.substring(math.max(0, s.length - n)));
      case 'MID':
        final s = _asString(_eval(_arg(args, 0)));
        final start = _asNumber(_eval(_arg(args, 1))).toInt() - 1;
        final len = _asNumber(_eval(_arg(args, 2))).toInt();
        if (start < 0) throw const FormulaError('#VALUE!');
        if (start >= s.length) return const StrVal('');
        return StrVal(s.substring(start, math.min(start + len, s.length)));
      case 'UPPER':
        return StrVal(_asString(_eval(_arg(args, 0))).toUpperCase());
      case 'LOWER':
        return StrVal(_asString(_eval(_arg(args, 0))).toLowerCase());
      case 'TRIM':
        return StrVal(_asString(_eval(_arg(args, 0)))
            .trim()
            .replaceAll(RegExp(r'\s+'), ' '));
      case 'VALUE':
        return NumVal(_asNumber(_eval(_arg(args, 0))));
      case 'VLOOKUP':
        return _vlookup(args);
      case 'INDEX':
        return _index(args);
      case 'MATCH':
        return _match(args);

      // ---- Datas & Horas ----
      case 'DATE':
        final y = _asNumber(_eval(_arg(args, 0))).toInt();
        final m = _asNumber(_eval(_arg(args, 1))).toInt();
        final d = _asNumber(_eval(_arg(args, 2))).toInt();
        return NumVal(DateUtil.getExcelDate(DateTime.utc(y, m, d)));
      case 'TIME':
        final h = _asNumber(_eval(_arg(args, 0))).toInt();
        final m = _asNumber(_eval(_arg(args, 1))).toInt();
        final s = _asNumber(_eval(_arg(args, 2))).toInt();
        return NumVal(((h * 3600 + m * 60 + s) % 86400) / 86400.0);
      case 'YEAR':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(dt.year.toDouble());
      case 'MONTH':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(dt.month.toDouble());
      case 'DAY':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(dt.day.toDouble());
      case 'HOUR':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(dt.hour.toDouble());
      case 'MINUTE':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(dt.minute.toDouble());
      case 'SECOND':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(dt.second.toDouble());
      case 'TODAY':
        final now = DateTime.now().toUtc();
        return NumVal(DateUtil.getExcelDate(DateTime.utc(now.year, now.month, now.day)));
      case 'NOW':
        return NumVal(DateUtil.getExcelDate(DateTime.now().toUtc()));
      case 'EDATE':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        final m = _asNumber(_eval(_arg(args, 1))).toInt();
        if (dt == null) throw const FormulaError('#VALUE!');
        return NumVal(DateUtil.getExcelDate(DateTime.utc(dt.year, dt.month + m, dt.day)));
      case 'EOMONTH':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        final m = _asNumber(_eval(_arg(args, 1))).toInt();
        if (dt == null) throw const FormulaError('#VALUE!');
        final lastDay = DateTime.utc(dt.year, dt.month + m + 1, 0);
        return NumVal(DateUtil.getExcelDate(lastDay));

      // ---- Matemática & Estatística Condicional ----
      case 'SUMIF':
        return _sumIf(args);
      case 'COUNTIF':
        return _countIf(args);
      case 'AVERAGEIF':
        return _averageIf(args);
      case 'SUMIFS':
        return _sumIfs(args);
      case 'COUNTIFS':
        return _countIfs(args);
      case 'AVERAGEIFS':
        return _averageIfs(args);
      case 'CEILING':
        final n = _asNumber(_eval(_arg(args, 0)));
        final s = _asNumber(_eval(_arg(args, 1)));
        if (s == 0) return const NumVal(0);
        return NumVal((n / s).ceilToDouble() * s);
      case 'FLOOR':
        final n = _asNumber(_eval(_arg(args, 0)));
        final s = _asNumber(_eval(_arg(args, 1)));
        if (s == 0) return const NumVal(0);
        return NumVal((n / s).floorToDouble() * s);
      case 'TRUNC':
        final n = _asNumber(_eval(_arg(args, 0)));
        final digits = args.length >= 2 ? _asNumber(_eval(args[1])).toInt() : 0;
        final factor = math.pow(10, digits).toDouble();
        return NumVal((n * factor).truncateToDouble() / factor);
      case 'SIGN':
        final n = _asNumber(_eval(_arg(args, 0)));
        return NumVal(n > 0 ? 1 : (n < 0 ? -1 : 0));
      case 'RAND':
        return NumVal(math.Random().nextDouble());
      case 'RANDBETWEEN':
        final b = _asNumber(_eval(_arg(args, 0))).toInt();
        final t = _asNumber(_eval(_arg(args, 1))).toInt();
        return NumVal((b + math.Random().nextInt(t - b + 1)).toDouble());
      case 'PI':
        return const NumVal(math.pi);
      case 'DEGREES':
        return NumVal(_asNumber(_eval(_arg(args, 0))) * 180 / math.pi);
      case 'RADIANS':
        return NumVal(_asNumber(_eval(_arg(args, 0))) * math.pi / 180);
      case 'SIN':
        return NumVal(math.sin(_asNumber(_eval(_arg(args, 0)))));
      case 'COS':
        return NumVal(math.cos(_asNumber(_eval(_arg(args, 0)))));
      case 'TAN':
        return NumVal(math.tan(_asNumber(_eval(_arg(args, 0)))));
      case 'ASIN':
        return NumVal(math.asin(_asNumber(_eval(_arg(args, 0)))));
      case 'ACOS':
        return NumVal(math.acos(_asNumber(_eval(_arg(args, 0)))));
      case 'ATAN':
        return NumVal(math.atan(_asNumber(_eval(_arg(args, 0)))));

      // ---- Texto ----
      case 'REPLACE':
        final oldStr = _asString(_eval(_arg(args, 0)));
        final start = _asNumber(_eval(_arg(args, 1))).toInt() - 1;
        final len = _asNumber(_eval(_arg(args, 2))).toInt();
        final rep = _asString(_eval(_arg(args, 3)));
        if (start < 0 || len < 0) throw const FormulaError('#VALUE!');
        final pre = start < oldStr.length ? oldStr.substring(0, start) : oldStr;
        final suf = (start + len) < oldStr.length ? oldStr.substring(start + len) : '';
        return StrVal(pre + rep + suf);
      case 'SUBSTITUTE':
        final t = _asString(_eval(_arg(args, 0)));
        final o = _asString(_eval(_arg(args, 1)));
        final n = _asString(_eval(_arg(args, 2)));
        if (args.length >= 4) {
          final instance = _asNumber(_eval(args[3])).toInt();
          var count = 0;
          final replaced = t.replaceAllMapped(o, (m) {
            count++;
            return count == instance ? n : m.group(0)!;
          });
          return StrVal(replaced);
        } else {
          return StrVal(t.replaceAll(o, n));
        }
      case 'EXACT':
        return BoolVal(_asString(_eval(_arg(args, 0))) == _asString(_eval(_arg(args, 1))));
      case 'REPT':
        final t = _asString(_eval(_arg(args, 0)));
        final n = _asNumber(_eval(_arg(args, 1))).toInt();
        if (n < 0) throw const FormulaError('#VALUE!');
        return StrVal(t * n);
      case 'FIND':
        final f = _asString(_eval(_arg(args, 0)));
        final w = _asString(_eval(_arg(args, 1)));
        final s = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() - 1 : 0;
        final idx = w.indexOf(f, math.max(0, s));
        if (idx < 0) throw const FormulaError('#VALUE!');
        return NumVal((idx + 1).toDouble());
      case 'SEARCH':
        final f = _asString(_eval(_arg(args, 0))).toLowerCase();
        final w = _asString(_eval(_arg(args, 1))).toLowerCase();
        final s = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() - 1 : 0;
        final idx = w.indexOf(f, math.max(0, s));
        if (idx < 0) throw const FormulaError('#VALUE!');
        return NumVal((idx + 1).toDouble());
      case 'T':
        final v = _eval(_arg(args, 0));
        return v is StrVal ? v : const StrVal('');

      // ---- Informação & Lógica ----
      case 'ISBLANK':
        return BoolVal(_eval(_arg(args, 0)) is BlankVal);
      case 'ISNUMBER':
        return BoolVal(_eval(_arg(args, 0)) is NumVal);
      case 'ISTEXT':
        return BoolVal(_eval(_arg(args, 0)) is StrVal);
      case 'ISNONTEXT':
        return BoolVal(_eval(_arg(args, 0)) is! StrVal);
      case 'ISLOGICAL':
        return BoolVal(_eval(_arg(args, 0)) is BoolVal);
      case 'ISERROR':
        try {
          return BoolVal(_eval(_arg(args, 0)) is ErrVal);
        } on FormulaError {
          return const BoolVal(true);
        }
      case 'ISNA':
        try {
          final v = _eval(_arg(args, 0));
          return BoolVal(v is ErrVal && v.code == '#N/A');
        } on FormulaError catch (e) {
          return BoolVal(e.code == '#N/A');
        }
      case 'NA':
        return const ErrVal('#N/A');
      case 'N':
        final v = _eval(_arg(args, 0));
        if (v is NumVal) return v;
        if (v is BoolVal) return NumVal(v.value ? 1 : 0);
        return const NumVal(0);
      case 'TYPE':
        final v = _eval(_arg(args, 0));
        if (v is NumVal) return const NumVal(1);
        if (v is StrVal) return const NumVal(2);
        if (v is BoolVal) return const NumVal(4);
        if (v is ErrVal) return const NumVal(16);
        if (v is RangeVal) return const NumVal(64);
        return const NumVal(1);
      case 'CHOOSE':
        final idx = _asNumber(_eval(_arg(args, 0))).toInt();
        if (idx < 1 || idx >= args.length) throw const FormulaError('#VALUE!');
        return _eval(args[idx]);
      case 'XLOOKUP':
        return _xlookup(args);
      default:
        throw const FormulaError('#NAME?');
    }
  }

  Expr _arg(List<Expr> args, int i) {
    if (i >= args.length) throw const FormulaError('#VALUE!');
    return args[i];
  }

  static double _round(double v, int digits) {
    final f = math.pow(10, digits).toDouble();
    return (v * f).roundToDouble() / f;
  }

  static double _roundDir(double v, int digits, {required bool up}) {
    final f = math.pow(10, digits).toDouble();
    final scaled = v * f;
    final r = up ? scaled.abs().ceilToDouble() : scaled.abs().floorToDouble();
    return (v < 0 ? -r : r) / f;
  }

  EvalValue _vlookup(List<Expr> args) {
    final key = _eval(_arg(args, 0));
    final table = _eval(_arg(args, 1));
    final colIdx = _asNumber(_eval(_arg(args, 2))).toInt();
    final approx = args.length < 4 || _asBool(_eval(args[3]));
    if (table is! RangeVal) throw const FormulaError('#VALUE!');
    if (colIdx < 1) throw const FormulaError('#VALUE!');

    int? matchRow;
    for (var r = 0; r < table.rows.length; r++) {
      final cell = table.rows[r][0];
      final cmp = _compare(cell, key);
      if (!approx) {
        if (cmp == 0) {
          matchRow = r;
          break;
        }
      } else {
        if (cmp <= 0) {
          matchRow = r; // maior valor <= key (assume ordenado)
        } else {
          break;
        }
      }
    }
    if (matchRow == null) throw const FormulaError('#N/A');
    final row = table.rows[matchRow];
    if (colIdx > row.length) throw const FormulaError('#REF!');
    return row[colIdx - 1];
  }

  EvalValue _index(List<Expr> args) {
    final area = _eval(_arg(args, 0));
    if (area is! RangeVal) return area;
    final rowNum = _asNumber(_eval(_arg(args, 1))).toInt();
    final colNum = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() : 1;
    final rows = area.rows;
    // vetor: uma linha ou uma coluna
    if (rows.length == 1) {
      final r = rows[0];
      final idx = args.length >= 3 ? colNum : rowNum;
      if (idx < 1 || idx > r.length) throw const FormulaError('#REF!');
      return r[idx - 1];
    }
    if (rows[0].length == 1 && args.length < 3) {
      if (rowNum < 1 || rowNum > rows.length) {
        throw const FormulaError('#REF!');
      }
      return rows[rowNum - 1][0];
    }
    if (rowNum < 1 || rowNum > rows.length) throw const FormulaError('#REF!');
    final row = rows[rowNum - 1];
    if (colNum < 1 || colNum > row.length) throw const FormulaError('#REF!');
    return row[colNum - 1];
  }

  EvalValue _match(List<Expr> args) {
    final key = _eval(_arg(args, 0));
    final area = _eval(_arg(args, 1));
    final type = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() : 1;
    if (area is! RangeVal) throw const FormulaError('#N/A');
    final flat = _flatten(area);
    if (type == 0) {
      for (var i = 0; i < flat.length; i++) {
        if (_compare(flat[i], key) == 0) return NumVal((i + 1).toDouble());
      }
      throw const FormulaError('#N/A');
    }
    // type 1: maior valor <= key (assume crescente); type -1: menor >= key.
    int? found;
    for (var i = 0; i < flat.length; i++) {
      final cmp = _compare(flat[i], key);
      if (type == 1 && cmp <= 0) {
        found = i;
      } else if (type == -1 && cmp >= 0) {
        found = i;
      }
    }
    if (found == null) throw const FormulaError('#N/A');
    return NumVal((found + 1).toDouble());
  }

  bool _matchesCriteria(EvalValue cell, EvalValue criteria) {
    if (criteria is StrVal) {
      final text = criteria.value.trim();
      if (text.startsWith('>=')) {
        final target = double.tryParse(text.substring(2).trim());
        if (target != null) return _asNumber(cell) >= target;
      } else if (text.startsWith('<=')) {
        final target = double.tryParse(text.substring(2).trim());
        if (target != null) return _asNumber(cell) <= target;
      } else if (text.startsWith('<>')) {
        final target = text.substring(2).trim();
        final numTarget = double.tryParse(target);
        if (numTarget != null) return _asNumber(cell) != numTarget;
        return _asString(cell).toUpperCase() != target.toUpperCase();
      } else if (text.startsWith('>')) {
        final target = double.tryParse(text.substring(1).trim());
        if (target != null) return _asNumber(cell) > target;
      } else if (text.startsWith('<')) {
        final target = double.tryParse(text.substring(1).trim());
        if (target != null) return _asNumber(cell) < target;
      } else if (text.startsWith('=')) {
        final target = text.substring(1).trim();
        final numTarget = double.tryParse(target);
        if (numTarget != null) return _asNumber(cell) == numTarget;
        return _asString(cell).toUpperCase() == target.toUpperCase();
      }
      if (text.contains('*') || text.contains('?')) {
        final pattern = '^${RegExp.escape(text).replaceAll(r'\*', '.*').replaceAll(r'\?', '.')}\$';
        return RegExp(pattern, caseSensitive: false).hasMatch(_asString(cell));
      }
    }
    return _compare(cell, criteria) == 0;
  }

  EvalValue _sumIf(List<Expr> args) {
    final rangeVal = _eval(_arg(args, 0));
    final critVal = _eval(_arg(args, 1));
    final sumRangeVal = args.length >= 3 ? _eval(args[2]) : rangeVal;
    final rangeFlat = _flatten(rangeVal);
    final sumFlat = _flatten(sumRangeVal);
    var sum = 0.0;
    for (var i = 0; i < rangeFlat.length; i++) {
      if (_matchesCriteria(rangeFlat[i], critVal)) {
        if (i < sumFlat.length) {
          final cell = sumFlat[i];
          if (cell is NumVal) sum += cell.value;
        }
      }
    }
    return NumVal(sum);
  }

  EvalValue _countIf(List<Expr> args) {
    final rangeVal = _eval(_arg(args, 0));
    final critVal = _eval(_arg(args, 1));
    var count = 0;
    for (final cell in _flatten(rangeVal)) {
      if (_matchesCriteria(cell, critVal)) count++;
    }
    return NumVal(count.toDouble());
  }

  EvalValue _averageIf(List<Expr> args) {
    final rangeVal = _eval(_arg(args, 0));
    final critVal = _eval(_arg(args, 1));
    final avgRangeVal = args.length >= 3 ? _eval(args[2]) : rangeVal;
    final rangeFlat = _flatten(rangeVal);
    final avgFlat = _flatten(avgRangeVal);
    var sum = 0.0;
    var count = 0;
    for (var i = 0; i < rangeFlat.length; i++) {
      if (_matchesCriteria(rangeFlat[i], critVal)) {
        if (i < avgFlat.length && avgFlat[i] is NumVal) {
          sum += (avgFlat[i] as NumVal).value;
          count++;
        }
      }
    }
    if (count == 0) throw const FormulaError('#DIV/0!');
    return NumVal(sum / count);
  }

  EvalValue _sumIfs(List<Expr> args) {
    final sumRangeFlat = _flatten(_eval(_arg(args, 0)));
    var count = sumRangeFlat.length;
    final critPairs = <(List<EvalValue>, EvalValue)>[];
    for (var i = 1; i < args.length; i += 2) {
      final r = _flatten(_eval(args[i]));
      final c = _eval(_arg(args, i + 1));
      critPairs.add((r, c));
      if (r.length < count) count = r.length;
    }
    var sum = 0.0;
    for (var i = 0; i < count; i++) {
      var ok = true;
      for (final (r, c) in critPairs) {
        if (!_matchesCriteria(r[i], c)) {
          ok = false;
          break;
        }
      }
      if (ok && sumRangeFlat[i] is NumVal) {
        sum += (sumRangeFlat[i] as NumVal).value;
      }
    }
    return NumVal(sum);
  }

  EvalValue _countIfs(List<Expr> args) {
    if (args.isEmpty) return const NumVal(0);
    final firstFlat = _flatten(_eval(_arg(args, 0)));
    var count = firstFlat.length;
    final critPairs = <(List<EvalValue>, EvalValue)>[];
    for (var i = 0; i < args.length; i += 2) {
      final r = _flatten(_eval(args[i]));
      final c = _eval(_arg(args, i + 1));
      critPairs.add((r, c));
      if (r.length < count) count = r.length;
    }
    var matched = 0;
    for (var i = 0; i < count; i++) {
      var ok = true;
      for (final (r, c) in critPairs) {
        if (!_matchesCriteria(r[i], c)) {
          ok = false;
          break;
        }
      }
      if (ok) matched++;
    }
    return NumVal(matched.toDouble());
  }

  EvalValue _averageIfs(List<Expr> args) {
    final avgRangeFlat = _flatten(_eval(_arg(args, 0)));
    var count = avgRangeFlat.length;
    final critPairs = <(List<EvalValue>, EvalValue)>[];
    for (var i = 1; i < args.length; i += 2) {
      final r = _flatten(_eval(args[i]));
      final c = _eval(_arg(args, i + 1));
      critPairs.add((r, c));
      if (r.length < count) count = r.length;
    }
    var sum = 0.0;
    var matched = 0;
    for (var i = 0; i < count; i++) {
      var ok = true;
      for (final (r, c) in critPairs) {
        if (!_matchesCriteria(r[i], c)) {
          ok = false;
          break;
        }
      }
      if (ok && avgRangeFlat[i] is NumVal) {
        sum += (avgRangeFlat[i] as NumVal).value;
        matched++;
      }
    }
    if (matched == 0) throw const FormulaError('#DIV/0!');
    return NumVal(sum / matched);
  }

  EvalValue _xlookup(List<Expr> args) {
    final key = _eval(_arg(args, 0));
    final lArr = _flatten(_eval(_arg(args, 1)));
    final rArr = _flatten(_eval(_arg(args, 2)));
    for (var i = 0; i < lArr.length; i++) {
      if (_compare(lArr[i], key) == 0) {
        if (i < rArr.length) return rArr[i];
        throw const FormulaError('#N/A');
      }
    }
    if (args.length >= 4) return _eval(args[3]);
    throw const FormulaError('#N/A');
  }
}

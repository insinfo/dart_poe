// Avaliador de formulas sobre o modelo do poe. Coercao de tipos e propagacao de
// erro no espirito do OperandResolver do POI (docs/03-mapa-poi.md §3.4).
// Primeira leva de funcoes; as 157 do POI entram por demanda.
library;

import 'dart:math' as math;

import '../usermodel/date_util.dart';
import '../util/cell_reference.dart';
import 'ast.dart';
import 'eval_value.dart';
import 'functions/dynamic_array.dart';
import 'functions/financial.dart';
import 'functions/matrix.dart';
import 'functions/statistical.dart';
import 'parser.dart';

class FormulaEvaluator {
  final FormulaContext context;
  final Map<String, EvalValue> _letScope = {};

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
        if (e.sheet == null && _letScope.isNotEmpty) {
          final refStr = CellReference.convertNumToColString(e.col) + '${e.row + 1}';
          final bound = _letScope[refStr.toUpperCase()];
          if (bound != null) return bound;
        }
        return context.resolveCell(e.sheet, e.row, e.col);
      case RangeExpr():
        return _evalRange(e);
      case UnaryExpr(:final op, :final operand):
        return _unary(op, operand);
      case BinaryExpr(:final op, :final left, :final right):
        return _binary(op, left, right);
      case FuncCall(:final name, :final args):
        return _func(name, args);
      case StructuredRefExpr(:final tableName, :final column, :final isThisRow, :final specialSection):
        return context.resolveStructuredReference(
          tableName,
          column,
          isThisRow: isThisRow,
          specialSection: specialSection,
        );
      case NameExpr(:final name):
        final bound = _letScope[name.toUpperCase()];
        if (bound != null) return bound;
        throw const FormulaError('#NAME?');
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
      case 'WEEKDAY':
        final dt = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        if (dt == null) throw const FormulaError('#VALUE!');
        final type = args.length >= 2 ? _asNumber(_eval(args[1])).toInt() : 1;
        final dw = dt.weekday; // Dart: Segunda=1 ... Domingo=7
        switch (type) {
          case 1:
            return NumVal(((dw % 7) + 1).toDouble()); // Domingo=1 ... Sabado=7
          case 2:
            return NumVal(dw.toDouble()); // Segunda=1 ... Domingo=7
          case 3:
            return NumVal((dw - 1).toDouble()); // Segunda=0 ... Domingo=6
          default:
            throw const FormulaError('#NUM!');
        }
      case 'DATEDIF':
        final start = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 0))));
        final end = DateUtil.getJavaDate(_asNumber(_eval(_arg(args, 1))));
        final unit = _asString(_eval(_arg(args, 2))).toUpperCase();
        if (start == null || end == null) throw const FormulaError('#VALUE!');
        if (start.isAfter(end)) throw const FormulaError('#NUM!');
        return NumVal(_dateDif(start, end, unit).toDouble());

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
      case 'ATAN2':
        final x = _asNumber(_eval(_arg(args, 0)));
        final y = _asNumber(_eval(_arg(args, 1)));
        if (x == 0 && y == 0) throw const FormulaError('#DIV/0!');
        return NumVal(math.atan2(y, x));
      case 'LOG':
        final n = _asNumber(_eval(_arg(args, 0)));
        final base = args.length >= 2 ? _asNumber(_eval(args[1])) : 10.0;
        if (n <= 0 || base <= 0 || base == 1) throw const FormulaError('#NUM!');
        return NumVal(math.log(n) / math.log(base));
      case 'LOG10':
        final n = _asNumber(_eval(_arg(args, 0)));
        if (n <= 0) throw const FormulaError('#NUM!');
        return NumVal(math.log(n) / math.ln10);
      case 'EXP':
        return NumVal(math.exp(_asNumber(_eval(_arg(args, 0)))));
      case 'FACT':
        final n = _asNumber(_eval(_arg(args, 0)));
        if (n < 0) throw const FormulaError('#NUM!');
        final ni = n.floor();
        var result = 1.0;
        for (var i = 2; i <= ni; i++) {
          result *= i;
        }
        return NumVal(result);
      case 'COMBIN':
        final n = _asNumber(_eval(_arg(args, 0))).toInt();
        final k = _asNumber(_eval(_arg(args, 1))).toInt();
        if (n < 0 || k < 0 || k > n) throw const FormulaError('#NUM!');
        return NumVal(_combin(n, k));
      case 'GCD':
        final ns = _intsFromArgs(args);
        if (ns.isEmpty) throw const FormulaError('#VALUE!');
        return NumVal(ns.reduce(_gcd).toDouble());
      case 'LCM':
        final ns = _intsFromArgs(args);
        if (ns.isEmpty) throw const FormulaError('#VALUE!');
        return NumVal(ns.reduce(_lcm).toDouble());

      // ---- Estatística ----
      case 'SUMPRODUCT':
        return _sumProduct(args);
      case 'COUNTBLANK':
        var c = 0;
        for (final cell in _flatten(_eval(_arg(args, 0)))) {
          if (cell is BlankVal) {
            c++;
          } else if (cell is StrVal && cell.value.isEmpty) {
            c++;
          }
        }
        return NumVal(c.toDouble());
      case 'RANK':
        return _rank(args);
      case 'LARGE':
        return _largeSmall(args, largest: true);
      case 'SMALL':
        return _largeSmall(args, largest: false);
      case 'MEDIAN':
        final ns = _numbersFromArgs(args)..sort();
        if (ns.isEmpty) throw const FormulaError('#NUM!');
        final mid = ns.length ~/ 2;
        return NumVal(ns.length.isOdd
            ? ns[mid]
            : (ns[mid - 1] + ns[mid]) / 2);
      case 'VAR':
        return NumVal(_variance(_numbersFromArgs(args), sample: true));
      case 'VARP':
        return NumVal(_variance(_numbersFromArgs(args), sample: false));
      case 'STDEV':
        return NumVal(math.sqrt(_variance(_numbersFromArgs(args), sample: true)));
      case 'STDEVP':
        return NumVal(math.sqrt(_variance(_numbersFromArgs(args), sample: false)));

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
      case 'PROPER':
        return StrVal(_proper(_asString(_eval(_arg(args, 0)))));
      case 'TEXT':
        final v = _eval(_arg(args, 0));
        final fmt = _asString(_eval(_arg(args, 1)));
        return StrVal(_textFormat(v, fmt));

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
      case 'ISERR':
        try {
          final v = _eval(_arg(args, 0));
          return BoolVal(v is ErrVal && v.code != '#N/A');
        } on FormulaError catch (e) {
          return BoolVal(e.code != '#N/A');
        }
      case 'IFNA':
        try {
          final v = _eval(_arg(args, 0));
          if (v is ErrVal && v.code == '#N/A') return _eval(_arg(args, 1));
          return v;
        } on FormulaError catch (e) {
          if (e.code == '#N/A') return _eval(_arg(args, 1));
          rethrow;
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
      case 'HLOOKUP':
        return _hlookup(args);
      case 'IFS':
        if (args.isEmpty || args.length % 2 != 0) {
          throw const FormulaError('#VALUE!');
        }
        for (var i = 0; i < args.length; i += 2) {
          if (_asBool(_eval(args[i]))) return _eval(args[i + 1]);
        }
        throw const FormulaError('#N/A');
      case 'SWITCH':
        if (args.length < 3) throw const FormulaError('#VALUE!');
        final target = _eval(_arg(args, 0));
        var i = 1;
        for (; i + 1 < args.length; i += 2) {
          final caseVal = _eval(args[i]);
          if (_compare(target, caseVal) == 0) return _eval(args[i + 1]);
        }
        if (i < args.length) return _eval(args[i]); // valor padrao
        throw const FormulaError('#N/A');

      // ---- Referência ----
      case 'ROW':
        if (args.isEmpty) throw const FormulaError('#VALUE!');
        return NumVal(_rowOf(_arg(args, 0)).toDouble());
      case 'COLUMN':
        if (args.isEmpty) throw const FormulaError('#VALUE!');
        return NumVal(_colOf(_arg(args, 0)).toDouble());
      case 'ROWS':
        return NumVal(_dimsOf(_arg(args, 0)).$1.toDouble());
      case 'COLUMNS':
        return NumVal(_dimsOf(_arg(args, 0)).$2.toDouble());

      // ---- Financeiras ----
      case 'PMT':
        final rate = _asNumber(_eval(_arg(args, 0)));
        final nper = _asNumber(_eval(_arg(args, 1)));
        final pv = _asNumber(_eval(_arg(args, 2)));
        final fv = args.length >= 4 ? _asNumber(_eval(args[3])) : 0.0;
        final type = args.length >= 5 ? _asNumber(_eval(args[4])).toInt() : 0;
        return NumVal(FinancialFunctions.pmt(rate, nper, pv, fv, type));
      case 'FV':
        final rate = _asNumber(_eval(_arg(args, 0)));
        final nper = _asNumber(_eval(_arg(args, 1)));
        final pmt = _asNumber(_eval(_arg(args, 2)));
        final pv = args.length >= 4 ? _asNumber(_eval(args[3])) : 0.0;
        final type = args.length >= 5 ? _asNumber(_eval(args[4])).toInt() : 0;
        return NumVal(FinancialFunctions.fv(rate, nper, pmt, pv, type));
      case 'PV':
        final rate = _asNumber(_eval(_arg(args, 0)));
        final nper = _asNumber(_eval(_arg(args, 1)));
        final pmt = _asNumber(_eval(_arg(args, 2)));
        final fv = args.length >= 4 ? _asNumber(_eval(args[3])) : 0.0;
        final type = args.length >= 5 ? _asNumber(_eval(args[4])).toInt() : 0;
        return NumVal(FinancialFunctions.pv(rate, nper, pmt, fv, type));
      case 'NPER':
        final rate = _asNumber(_eval(_arg(args, 0)));
        final pmt = _asNumber(_eval(_arg(args, 1)));
        final pv = _asNumber(_eval(_arg(args, 2)));
        final fv = args.length >= 4 ? _asNumber(_eval(args[3])) : 0.0;
        final type = args.length >= 5 ? _asNumber(_eval(args[4])).toInt() : 0;
        return NumVal(FinancialFunctions.nper(rate, pmt, pv, fv, type));
      case 'NPV':
        final rate = _asNumber(_eval(_arg(args, 0)));
        final values = _numbersFromArgs(args.sublist(1));
        return NumVal(FinancialFunctions.npv(rate, values));
      case 'IRR':
        final values = _numbersFromArgs([_arg(args, 0)]);
        final guess = args.length >= 2 ? _asNumber(_eval(args[1])) : 0.1;
        return NumVal(FinancialFunctions.irr(values, guess));
      case 'RATE':
        final nper = _asNumber(_eval(_arg(args, 0)));
        final pmt = _asNumber(_eval(_arg(args, 1)));
        final pv = _asNumber(_eval(_arg(args, 2)));
        final fv = args.length >= 4 ? _asNumber(_eval(args[3])) : 0.0;
        final type = args.length >= 5 ? _asNumber(_eval(args[4])).toInt() : 0;
        final guess = args.length >= 6 ? _asNumber(_eval(args[5])) : 0.1;
        return NumVal(FinancialFunctions.rate(nper, pmt, pv, fv, type, guess));

      // ---- Estatísticas Avançadas ----
      case 'STDEV.S':
        return NumVal(StatisticalFunctions.stdev(_numbersFromArgs(args), sample: true));
      case 'STDEV.P':
        return NumVal(StatisticalFunctions.stdev(_numbersFromArgs(args), sample: false));
      case 'VAR.S':
        return NumVal(StatisticalFunctions.variance(_numbersFromArgs(args), sample: true));
      case 'VAR.P':
        return NumVal(StatisticalFunctions.variance(_numbersFromArgs(args), sample: false));
      case 'PERCENTILE' || 'PERCENTILE.INC':
        final ns = _numbersFromArgs([_arg(args, 0)]);
        final k = _asNumber(_eval(_arg(args, 1)));
        return NumVal(StatisticalFunctions.percentile(ns, k, inclusive: true));
      case 'PERCENTILE.EXC':
        final ns = _numbersFromArgs([_arg(args, 0)]);
        final k = _asNumber(_eval(_arg(args, 1)));
        return NumVal(StatisticalFunctions.percentile(ns, k, inclusive: false));
      case 'RANK.EQ':
        final val = _asNumber(_eval(_arg(args, 0)));
        final ns = _numbersFromArgs([_arg(args, 1)]);
        final ord = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() : 0;
        return NumVal(StatisticalFunctions.rank(val, ns, order: ord, average: false));
      case 'RANK.AVG':
        final val = _asNumber(_eval(_arg(args, 0)));
        final ns = _numbersFromArgs([_arg(args, 1)]);
        final ord = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() : 0;
        return NumVal(StatisticalFunctions.rank(val, ns, order: ord, average: true));
      case 'CORREL':
        final x = _numbersFromArgs([_arg(args, 0)]);
        final y = _numbersFromArgs([_arg(args, 1)]);
        return NumVal(StatisticalFunctions.correl(x, y));
      case 'COVARIANCE.S':
        final x = _numbersFromArgs([_arg(args, 0)]);
        final y = _numbersFromArgs([_arg(args, 1)]);
        return NumVal(StatisticalFunctions.covariance(x, y, sample: true));
      case 'COVARIANCE.P':
        final x = _numbersFromArgs([_arg(args, 0)]);
        final y = _numbersFromArgs([_arg(args, 1)]);
        return NumVal(StatisticalFunctions.covariance(x, y, sample: false));
      case 'MODE.SNGL':
        final ns = _numbersFromArgs(args);
        return NumVal(StatisticalFunctions.mode(ns));
      case 'GEOMEAN':
        final ns = _numbersFromArgs(args);
        return NumVal(StatisticalFunctions.geomean(ns));
      case 'HARMEAN':
        final ns = _numbersFromArgs(args);
        return NumVal(StatisticalFunctions.harmean(ns));

      // ---- Matrizes & Subtotais ----
      case 'SUBTOTAL':
        final fnCode = _asNumber(_eval(_arg(args, 0))).toInt();
        final ns = _numbersFromArgs(args.sublist(1));
        return NumVal(MatrixFunctions.subtotal(fnCode, ns));
      case 'MMULT':
        final a = _evalRangeOrMatrix(_arg(args, 0));
        final b = _evalRangeOrMatrix(_arg(args, 1));
        return MatrixFunctions.mmult(a, b);
      case 'TRANSPOSE':
        final a = _evalRangeOrMatrix(_arg(args, 0));
        return MatrixFunctions.transpose(a);
      case 'MDETERM':
        final a = _evalRangeOrMatrix(_arg(args, 0));
        return NumVal(MatrixFunctions.mdeterm(a));

      // ---- Funções Modernas / Matrizes Dinâmicas ----
      case 'SEQUENCE':
        final rows = _asNumber(_eval(_arg(args, 0))).toInt();
        final cols = args.length >= 2 ? _asNumber(_eval(args[1])).toInt() : 1;
        final start = args.length >= 3 ? _asNumber(_eval(args[2])) : 1.0;
        final step = args.length >= 4 ? _asNumber(_eval(args[3])) : 1.0;
        return DynamicArrayFunctions.sequence(rows, cols, start, step);
      case 'UNIQUE':
        final arr = _evalRangeOrMatrix(_arg(args, 0));
        final byCol = args.length >= 2 ? _asBool(_eval(args[1])) : false;
        final exactlyOnce = args.length >= 3 ? _asBool(_eval(args[2])) : false;
        return DynamicArrayFunctions.unique(arr, byCol: byCol, exactlyOnce: exactlyOnce);
      case 'SORT':
        final arr = _evalRangeOrMatrix(_arg(args, 0));
        final sortIndex = args.length >= 2 ? _asNumber(_eval(args[1])).toInt() : 1;
        final sortOrder = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() : 1;
        final byCol = args.length >= 4 ? _asBool(_eval(args[3])) : false;
        return DynamicArrayFunctions.sort(arr, sortIndex: sortIndex, sortOrder: sortOrder, byCol: byCol);
      case 'FILTER':
        final arr = _evalRangeOrMatrix(_arg(args, 0));
        final inc = _evalRangeOrMatrix(_arg(args, 1));
        final ifEmpty = args.length >= 3 ? _eval(args[2]) : null;
        return DynamicArrayFunctions.filter(arr, inc, ifEmpty);
      case 'XMATCH':
        final lookupVal = _eval(_arg(args, 0));
        final lookupArr = _evalRangeOrMatrix(_arg(args, 1));
        final matchMode = args.length >= 3 ? _asNumber(_eval(args[2])).toInt() : 0;
        final searchMode = args.length >= 4 ? _asNumber(_eval(args[3])).toInt() : 1;
        return NumVal(DynamicArrayFunctions.xmatch(lookupVal, lookupArr, matchMode: matchMode, searchMode: searchMode).toDouble());
      case 'LET':
        if (args.length < 3 || args.length.isEven) throw const FormulaError('#VALUE!');
        final prevScope = Map<String, EvalValue>.from(_letScope);
        try {
          for (var i = 0; i < args.length - 1; i += 2) {
            final nameNode = args[i];
            String varName;
            if (nameNode is NameExpr) {
              varName = nameNode.name;
            } else if (nameNode is RefExpr && nameNode.sheet == null) {
              varName = CellReference.convertNumToColString(nameNode.col) + '${nameNode.row + 1}';
            } else {
              varName = _asString(_eval(nameNode));
            }
            final val = _eval(args[i + 1]);
            _letScope[varName.toUpperCase()] = val;
          }
          return _eval(args.last);
        } finally {
          _letScope.clear();
          _letScope.addAll(prevScope);
        }
      default:
        throw const FormulaError('#NAME?');
    }
  }

  RangeVal _evalRangeOrMatrix(Expr e) {
    final v = _eval(e);
    if (v is RangeVal) return v;
    return RangeVal([[v]]);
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

  EvalValue _hlookup(List<Expr> args) {
    final key = _eval(_arg(args, 0));
    final table = _eval(_arg(args, 1));
    final rowIdx = _asNumber(_eval(_arg(args, 2))).toInt();
    final approx = args.length < 4 || _asBool(_eval(args[3]));
    if (table is! RangeVal) throw const FormulaError('#VALUE!');
    if (rowIdx < 1) throw const FormulaError('#VALUE!');
    if (table.rows.isEmpty) throw const FormulaError('#N/A');

    int? matchCol;
    final headerRow = table.rows[0];
    for (var c = 0; c < headerRow.length; c++) {
      final cell = headerRow[c];
      final cmp = _compare(cell, key);
      if (!approx) {
        if (cmp == 0) {
          matchCol = c;
          break;
        }
      } else {
        if (cmp <= 0) {
          matchCol = c; // maior valor <= key (assume ordenado)
        } else {
          break;
        }
      }
    }
    if (matchCol == null) throw const FormulaError('#N/A');
    if (rowIdx > table.rows.length) throw const FormulaError('#REF!');
    return table.rows[rowIdx - 1][matchCol];
  }

  // ---- Referência (ROW/COLUMN/ROWS/COLUMNS) ----
  // Observacao: ROW()/COLUMN() sem argumento exigiriam saber qual celula esta
  // sendo avaliada; o FormulaContext atual nao expoe essa informacao, entao
  // so a forma com referencia explicita e suportada (fiel ao Excel para esse
  // uso; a forma sem args lanca #VALUE!).
  int _rowOf(Expr e) {
    switch (e) {
      case RefExpr(:final row):
        return row + 1;
      case RangeExpr(:final r1, :final r2):
        return math.min(r1, r2) + 1;
      default:
        throw const FormulaError('#VALUE!');
    }
  }

  int _colOf(Expr e) {
    switch (e) {
      case RefExpr(:final col):
        return col + 1;
      case RangeExpr(:final c1, :final c2):
        return math.min(c1, c2) + 1;
      default:
        throw const FormulaError('#VALUE!');
    }
  }

  (int, int) _dimsOf(Expr e) {
    switch (e) {
      case RefExpr():
        return (1, 1);
      case RangeExpr(:final r1, :final r2, :final c1, :final c2):
        final rows = (r1 > r2 ? r1 - r2 : r2 - r1) + 1;
        final cols = (c1 > c2 ? c1 - c2 : c2 - c1) + 1;
        return (rows, cols);
      default:
        throw const FormulaError('#VALUE!');
    }
  }

  // ---- Estatística: helpers ----

  /// Coercao usada por SUMPRODUCT: texto nao numerico e tratado como 0
  /// (diferente de _asNumber, que lancaria #VALUE!); erro sempre propaga.
  double _sumProductCoerce(EvalValue v) {
    if (v is NumVal) return v.value;
    if (v is BoolVal) return v.value ? 1 : 0;
    if (v is ErrVal) throw FormulaError(v.code);
    return 0; // StrVal nao numerico ou BlankVal
  }

  EvalValue _sumProduct(List<Expr> args) {
    if (args.isEmpty) throw const FormulaError('#VALUE!');
    final arrays = args.map((a) => _flatten(_eval(a))).toList();
    final len = arrays[0].length;
    for (final arr in arrays) {
      if (arr.length != len) throw const FormulaError('#VALUE!');
    }
    var total = 0.0;
    for (var i = 0; i < len; i++) {
      var prod = 1.0;
      for (final arr in arrays) {
        prod *= _sumProductCoerce(arr[i]);
      }
      total += prod;
    }
    return NumVal(total);
  }

  EvalValue _rank(List<Expr> args) {
    final number = _asNumber(_eval(_arg(args, 0)));
    final arr = _flatten(_eval(_arg(args, 1)))
        .whereType<NumVal>()
        .map((e) => e.value)
        .toList();
    final order = args.length >= 3 ? _asNumber(_eval(args[2])) : 0;
    if (!arr.contains(number)) throw const FormulaError('#N/A');
    final rank = order == 0
        ? arr.where((v) => v > number).length + 1
        : arr.where((v) => v < number).length + 1;
    return NumVal(rank.toDouble());
  }

  EvalValue _largeSmall(List<Expr> args, {required bool largest}) {
    final arr = _flatten(_eval(_arg(args, 0)))
        .whereType<NumVal>()
        .map((e) => e.value)
        .toList()
      ..sort();
    final k = _asNumber(_eval(_arg(args, 1))).toInt();
    if (k < 1 || k > arr.length) throw const FormulaError('#NUM!');
    return NumVal(largest ? arr[arr.length - k] : arr[k - 1]);
  }

  double _variance(List<double> ns, {required bool sample}) {
    final minCount = sample ? 2 : 1;
    if (ns.length < minCount) throw const FormulaError('#DIV/0!');
    final mean = ns.reduce((a, b) => a + b) / ns.length;
    final sq = ns.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b);
    return sq / (ns.length - (sample ? 1 : 0));
  }

  List<int> _intsFromArgs(List<Expr> args) {
    return _numbersFromArgs(args).map((v) {
      if (v < 0 || v != v.truncateToDouble()) throw const FormulaError('#NUM!');
      return v.toInt();
    }).toList();
  }

  static int _gcd(int a, int b) {
    a = a.abs();
    b = b.abs();
    while (b != 0) {
      final t = b;
      b = a % b;
      a = t;
    }
    return a;
  }

  static int _lcm(int a, int b) {
    if (a == 0 || b == 0) return 0;
    return (a ~/ _gcd(a, b) * b).abs();
  }

  static double _combin(int n, int k) {
    var kk = k;
    if (kk > n - kk) kk = n - kk;
    var result = 1.0;
    for (var i = 0; i < kk; i++) {
      result = result * (n - i) / (i + 1);
    }
    return result.roundToDouble();
  }

  // ---- Datas: helper DATEDIF ----

  static int _dateDif(DateTime start, DateTime end, String unit) {
    switch (unit) {
      case 'Y':
        var y = end.year - start.year;
        if (end.month < start.month ||
            (end.month == start.month && end.day < start.day)) {
          y--;
        }
        return y;
      case 'M':
        var m = (end.year - start.year) * 12 + (end.month - start.month);
        if (end.day < start.day) m--;
        return m;
      case 'D':
        return end.difference(start).inDays;
      case 'MD':
        var d = end.day - start.day;
        if (d < 0) {
          final prevMonthLastDay = DateTime.utc(end.year, end.month, 0);
          d += prevMonthLastDay.day;
        }
        return d;
      case 'YM':
        var m = end.month - start.month;
        if (end.day < start.day) m--;
        if (m < 0) m += 12;
        return m;
      case 'YD':
        var sameYearStart = DateTime.utc(end.year, start.month, start.day);
        if (sameYearStart.isAfter(end)) {
          sameYearStart = DateTime.utc(end.year - 1, start.month, start.day);
        }
        return end.difference(sameYearStart).inDays;
      default:
        throw const FormulaError('#NUM!');
    }
  }

  // ---- Texto: helpers PROPER/TEXT ----

  static String _proper(String s) {
    final buf = StringBuffer();
    var newWord = true;
    for (final ch in s.split('')) {
      if (RegExp(r'[a-zA-Z]').hasMatch(ch)) {
        buf.write(newWord ? ch.toUpperCase() : ch.toLowerCase());
        newWord = false;
      } else {
        buf.write(ch);
        newWord = true;
      }
    }
    return buf.toString();
  }

  String _textFormat(EvalValue v, String fmt) {
    if (DateUtil.isADateFormat(1, fmt)) {
      final serial = _asNumber(v);
      final dt = DateUtil.getJavaDate(serial);
      if (dt == null) throw const FormulaError('#VALUE!');
      return _dateFormatToken(dt, fmt);
    }
    return _numberFormatToken(_asNumber(v), fmt);
  }

  /// Substituicao simplificada de tokens de data (yyyy/yy/mm/dd/hh/ss e as
  /// variantes de 1 digito). Nao trata nomes de mes/dia por extenso.
  static String _dateFormatToken(DateTime dt, String fmt) {
    var result = fmt;
    result = result.replaceAll('yyyy', dt.year.toString().padLeft(4, '0'));
    result =
        result.replaceAll('yy', (dt.year % 100).toString().padLeft(2, '0'));
    result = result.replaceAll('mm', dt.month.toString().padLeft(2, '0'));
    result = result.replaceAll('dd', dt.day.toString().padLeft(2, '0'));
    result = result.replaceAll('hh', dt.hour.toString().padLeft(2, '0'));
    result = result.replaceAll('ss', dt.second.toString().padLeft(2, '0'));
    result = result.replaceAll('m', dt.month.toString());
    result = result.replaceAll('d', dt.day.toString());
    result = result.replaceAll('y', dt.year.toString());
    result = result.replaceAll('h', dt.hour.toString());
    result = result.replaceAll('s', dt.second.toString());
    return result;
  }

  /// Formatacao numerica simplificada: reconhece '%', separador de milhar
  /// ',' e numero de casas decimais a partir dos '0'/'#' apos o ponto.
  static String _numberFormatToken(double value, String fmt) {
    var v = value;
    var f = fmt;
    var percent = false;
    if (f.contains('%')) {
      percent = true;
      v = v * 100;
      f = f.replaceAll('%', '');
    }
    final thousands = f.contains(',');
    f = f.replaceAll(',', '');
    var decimals = 0;
    final dotIdx = f.indexOf('.');
    if (dotIdx >= 0) {
      decimals = f.substring(dotIdx + 1).replaceAll(RegExp(r'[^0#]'), '').length;
    }
    var s = v.toStringAsFixed(decimals);
    if (thousands) s = _addThousands(s);
    return percent ? '$s%' : s;
  }

  static String _addThousands(String s) {
    final neg = s.startsWith('-');
    final body = neg ? s.substring(1) : s;
    final parts = body.split('.');
    final intPart = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
      buf.write(intPart[i]);
    }
    var result = buf.toString();
    if (parts.length > 1) result += '.${parts[1]}';
    return neg ? '-$result' : result;
  }
}

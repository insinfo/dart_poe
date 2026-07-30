// Renderizacao de format-code de data/hora do Excel (subconjunto comum, en-US).
// Resolve a ambiguidade m = mes vs minuto (minuto se adjacente a hora/segundo),
// tokens y/m/d/h/s, nomes de mes/dia, AM/PM. Elapsed [h]/[m]/[s] e sub-segundos
// finos ficam para o porte completo. Ver docs/08-roadmap.md Fase 8.5.
library;

import '../usermodel/date_util.dart';

const List<String> _monthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec' //
];
const List<String> _monthLong = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December' //
];
// DateTime.weekday: 1=Mon..7=Sun
const List<String> _dayShort = [
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun' //
];
const List<String> _dayLong = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday' //
];

class _Tok {
  final String kind; // 'field' | 'lit' | 'ampm'
  final String ch; // letra do campo (minuscula)
  int len;
  final String text;
  bool isMinute = false;
  _Tok.field(this.ch, this.len)
      : kind = 'field',
        text = '';
  _Tok.lit(this.text)
      : kind = 'lit',
        ch = '',
        len = 0;
  _Tok.ampm()
      : kind = 'ampm',
        ch = '',
        len = 0,
        text = '';
}

class DateSection {
  final List<_Tok> _toks;
  final bool _has12h;

  DateSection._(this._toks, this._has12h);

  static DateSection parse(String section) {
    final toks = <_Tok>[];
    var i = 0;
    var has12h = false;
    final lower = section;
    while (i < lower.length) {
      final c = lower[i];
      final cl = c.toLowerCase();
      if ('ymdhs'.contains(cl)) {
        var j = i;
        while (j < lower.length && lower[j].toLowerCase() == cl) {
          j++;
        }
        toks.add(_Tok.field(cl, j - i));
        i = j;
        continue;
      }
      // AM/PM ou A/P
      if ((cl == 'a') &&
          (lower.substring(i).toLowerCase().startsWith('am/pm') ||
              lower.substring(i).toLowerCase().startsWith('a/p'))) {
        final isFull = lower.substring(i).toLowerCase().startsWith('am/pm');
        toks.add(_Tok.ampm());
        has12h = true;
        i += isFull ? 5 : 3;
        continue;
      }
      if (c == '"') {
        final end = lower.indexOf('"', i + 1);
        toks.add(_Tok.lit(
            end < 0 ? lower.substring(i + 1) : lower.substring(i + 1, end)));
        i = end < 0 ? lower.length : end + 1;
        continue;
      }
      if (c == '\\' && i + 1 < lower.length) {
        toks.add(_Tok.lit(lower[i + 1]));
        i += 2;
        continue;
      }
      if (c == '[') {
        final end = lower.indexOf(']', i);
        i = end < 0 ? lower.length : end + 1;
        continue;
      }
      toks.add(_Tok.lit(c));
      i++;
    }

    // resolve m = minuto se adjacente a hora (anterior) ou segundo (posterior).
    final fields = <int>[];
    for (var k = 0; k < toks.length; k++) {
      if (toks[k].kind == 'field') fields.add(k);
    }
    for (var fi = 0; fi < fields.length; fi++) {
      final t = toks[fields[fi]];
      if (t.ch != 'm') continue;
      final prev = fi > 0 ? toks[fields[fi - 1]] : null;
      final next = fi < fields.length - 1 ? toks[fields[fi + 1]] : null;
      if ((prev != null && prev.ch == 'h') ||
          (next != null && next.ch == 's')) {
        t.isMinute = true;
      }
    }
    return DateSection._(toks, has12h);
  }

  String format(double serial, {bool use1904 = false}) {
    final dt = DateUtil.getJavaDate(serial, use1904windowing: use1904)!;
    final sb = StringBuffer();
    for (final t in _toks) {
      switch (t.kind) {
        case 'lit':
          sb.write(t.text);
        case 'ampm':
          sb.write(dt.hour < 12 ? 'AM' : 'PM');
        case 'field':
          sb.write(_field(t, dt));
      }
    }
    return sb.toString();
  }

  String _field(_Tok t, DateTime dt) {
    switch (t.ch) {
      case 'y':
        return t.len <= 2
            ? (dt.year % 100).toString().padLeft(2, '0')
            : dt.year.toString().padLeft(4, '0');
      case 'm':
        if (t.isMinute) {
          return t.len >= 2
              ? dt.minute.toString().padLeft(2, '0')
              : dt.minute.toString();
        }
        switch (t.len) {
          case 1:
            return dt.month.toString();
          case 2:
            return dt.month.toString().padLeft(2, '0');
          case 3:
            return _monthShort[dt.month - 1];
          default:
            return t.len >= 5
                ? _monthLong[dt.month - 1][0]
                : _monthLong[dt.month - 1];
        }
      case 'd':
        switch (t.len) {
          case 1:
            return dt.day.toString();
          case 2:
            return dt.day.toString().padLeft(2, '0');
          case 3:
            return _dayShort[dt.weekday - 1];
          default:
            return _dayLong[dt.weekday - 1];
        }
      case 'h':
        var h = dt.hour;
        if (_has12h) {
          h = h % 12;
          if (h == 0) h = 12;
        }
        return t.len >= 2 ? h.toString().padLeft(2, '0') : h.toString();
      case 's':
        return t.len >= 2
            ? dt.second.toString().padLeft(2, '0')
            : dt.second.toString();
      default:
        return '';
    }
  }
}

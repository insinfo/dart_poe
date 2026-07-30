// Interpretacao de uma secao de format-code numerico do Excel (subconjunto).
// Separadores en-US (POI default): '.' decimal, ',' milhar. Cobre placeholders
// (# 0 ?), agrupamento, percentual, escala por virgula final, e literais
// (aspas, \\escape, $ - + ( ) espaco). Casos raros (fracao ?/?, cientifico)
// ficam para o porte completo de ss/format. Ver docs/08-roadmap.md Fase 8.5.
library;

class NumberSection {
  final String prefix;
  final String suffix;
  final int intMinDigits;
  final int decimals;
  final bool grouping;
  final int percent; // nro de '%'
  final int scaleCommas; // virgulas de escala (divide por 1000 cada)

  NumberSection({
    required this.prefix,
    required this.suffix,
    required this.intMinDigits,
    required this.decimals,
    required this.grouping,
    required this.percent,
    required this.scaleCommas,
  });

  static NumberSection parse(String section) {
    final prefix = StringBuffer();
    final suffix = StringBuffer();
    var intMin = 0;
    var decimals = 0;
    var grouping = false;
    var percent = 0;
    var scaleCommas = 0;

    var inFraction = false;
    var seenPlaceholder = false;
    var trailingCommas = 0; // virgulas logo apos ultimo digito

    var i = 0;
    while (i < section.length) {
      final c = section[i];
      switch (c) {
        case '"': // literal entre aspas
          final end = section.indexOf('"', i + 1);
          final lit = end < 0 ? section.substring(i + 1) : section.substring(i + 1, end);
          (seenPlaceholder ? suffix : prefix).write(lit);
          i = end < 0 ? section.length : end + 1;
          continue;
        case '\\': // proximo char literal
          if (i + 1 < section.length) {
            (seenPlaceholder ? suffix : prefix).write(section[i + 1]);
            i += 2;
            continue;
          }
          i++;
          continue;
        case '_': // '_x' reserva espaco da largura de x -> um espaco (fiel POI)
          (seenPlaceholder ? suffix : prefix).write(' ');
          i += 2; // pula o char de referencia
          continue;
        case '*': // '*x' preenche com x -> ignorado no formatter simples
          i += 2;
          continue;
        case '[': // cor/condicao — ignora
          final end = section.indexOf(']', i);
          i = end < 0 ? section.length : end + 1;
          continue;
        case '0':
        case '#':
        case '?':
          seenPlaceholder = true;
          trailingCommas = 0;
          if (inFraction) {
            decimals++;
          } else if (c == '0') {
            intMin++;
          }
          i++;
          continue;
        case '.':
          inFraction = true;
          i++;
          continue;
        case ',':
          if (!seenPlaceholder) {
            // virgula antes de qualquer digito: raro, ignora
          } else if (inFraction) {
            // ignora
          } else {
            grouping = true;
            trailingCommas++;
          }
          i++;
          continue;
        case '%':
          percent++;
          (seenPlaceholder ? suffix : prefix).write('%');
          i++;
          continue;
        default:
          (seenPlaceholder ? suffix : prefix).write(c);
          i++;
          continue;
      }
    }
    // virgulas apos o ultimo digito (e sem fracao) sao escala /1000.
    scaleCommas = trailingCommas;
    if (scaleCommas > 0) grouping = grouping && false || grouping; // mantem

    return NumberSection(
      prefix: prefix.toString(),
      suffix: suffix.toString(),
      intMinDigits: intMin,
      decimals: decimals,
      grouping: grouping,
      percent: percent,
      scaleCommas: scaleCommas,
    );
  }

  /// Formata [value] (ja em valor absoluto se a secao cuida do sinal externo).
  String format(double value) {
    var v = value;
    for (var p = 0; p < percent; p++) {
      v *= 100;
    }
    for (var s = 0; s < scaleCommas; s++) {
      v /= 1000;
    }

    // arredonda para 'decimals' casas
    final factor = _pow10(decimals);
    final factorInt = factor.toInt();
    final rounded = (v * factor).roundToDouble() / factor;
    final neg = rounded < 0;
    final abs = rounded.abs();

    var intPart = abs.truncate();
    final fracValue = abs - intPart;

    var intStr = intPart.toString();
    // corrige possivel arredondamento que empurra o inteiro
    var fracStr = '';
    if (decimals > 0) {
      var f = (fracValue * factor).round();
      if (f >= factorInt) {
        f -= factorInt;
        intPart += 1;
        intStr = intPart.toString();
      }
      fracStr = f.toString().padLeft(decimals, '0');
    }

    if (intStr.length < intMinDigits) {
      intStr = intStr.padLeft(intMinDigits, '0');
    }
    if (grouping) intStr = _group(intStr);

    final sb = StringBuffer();
    sb.write(prefix);
    if (neg && !prefix.contains('(')) sb.write('-');
    sb.write(intStr);
    if (decimals > 0) {
      sb..write('.')..write(fracStr);
    }
    sb.write(suffix);
    return sb.toString();
  }

  static String _group(String digits) {
    final sb = StringBuffer();
    final n = digits.length;
    for (var i = 0; i < n; i++) {
      if (i > 0 && (n - i) % 3 == 0) sb.write(',');
      sb.write(digits[i]);
    }
    return sb.toString();
  }

  static double _pow10(int n) {
    var r = 1.0;
    for (var i = 0; i < n; i++) {
      r *= 10;
    }
    return r;
  }
}

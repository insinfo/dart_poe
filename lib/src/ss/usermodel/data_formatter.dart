// port of org.apache.poi.ss.usermodel.DataFormatter (subconjunto)
//
// Aplica a format string de uma celula a seu valor, produzindo o texto exibido.
// Cobre General, texto (@), numeros (decimais, milhar, %, secoes +/-/0) e
// datas/horas comuns. Casos raros (fracao, cientifico, cor) ficam para o porte
// completo de ss/format. Ver docs/08-roadmap.md Fase 8.5.
library;

import '../format/date_section.dart';
import '../format/number_section.dart';
import 'cell.dart';
import 'cell_type.dart';
import 'cell_value.dart';
import 'date_util.dart';

class DataFormatter {
  const DataFormatter();

  /// Texto exibido de uma celula, conforme seu tipo e estilo.
  String formatCellValue(Cell cell) {
    switch (cell.cellType) {
      case CellType.blank:
        return '';
      case CellType.string:
        return cell.stringCellValue;
      case CellType.boolean:
        return cell.booleanCellValue ? 'TRUE' : 'FALSE';
      case CellType.error:
        final v = cell.value;
        return v is ErrorValue ? v.code : '#ERR';
      case CellType.numeric:
        final style = cell.cellStyle;
        final fmtIndex = style?.dataFormat ?? 0;
        final fmtStr = style?.dataFormatString ?? 'General';
        return formatRawCellContents(cell.numericCellValue, fmtIndex, fmtStr);
      case CellType.formula:
        return _formatCached(cell);
    }
  }

  String _formatCached(Cell cell) {
    final v = cell.value;
    if (v is! FormulaValue) return '';
    final cached = v.cached;
    switch (cached) {
      case NumberValue(:final value):
        final style = cell.cellStyle;
        return formatRawCellContents(
            value, style?.dataFormat ?? 0, style?.dataFormatString ?? 'General');
      case TextValue(:final value):
        return value;
      case BoolValue(:final value):
        return value ? 'TRUE' : 'FALSE';
      case ErrorValue(:final code):
        return code;
      default:
        return '';
    }
  }

  /// Aplica [formatString] a um valor numerico bruto.
  String formatRawCellContents(
      double value, int formatIndex, String formatString) {
    final fs = formatString.isEmpty ? 'General' : formatString;
    if (fs == 'General' || fs == 'GENERAL' || fs == '@') {
      return _general(value);
    }
    if (DateUtil.isADateFormat(formatIndex, fs)) {
      final section = _splitSections(fs).first;
      return DateSection.parse(section).format(value);
    }
    return _formatNumber(value, fs);
  }

  String _formatNumber(double value, String formatString) {
    final sections = _splitSections(formatString);
    String section;
    double arg;
    if (value < 0 && sections.length >= 2) {
      section = sections[1];
      arg = value.abs();
    } else if (value == 0 && sections.length >= 3) {
      section = sections[2];
      arg = 0;
    } else {
      section = sections[0];
      arg = value;
    }
    return NumberSection.parse(section).format(arg);
  }

  /// Formatacao "General": inteiro sem casas; senao repr. curta sem zeros a mais.
  String _general(double value) {
    if (value == value.truncateToDouble() && value.abs() < 1e15) {
      return value.toInt().toString();
    }
    var s = value.toString();
    if (s.contains('.') && !s.contains('e') && !s.contains('E')) {
      s = s.replaceFirst(RegExp(r'0+$'), '');
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// Divide o format-code em secoes por ';' respeitando aspas e colchetes.
  static List<String> _splitSections(String format) {
    final sections = <String>[];
    final sb = StringBuffer();
    var inQuote = false;
    var inBracket = false;
    for (var i = 0; i < format.length; i++) {
      final c = format[i];
      if (c == '"' && !inBracket) {
        inQuote = !inQuote;
        sb.write(c);
      } else if (c == '[' && !inQuote) {
        inBracket = true;
        sb.write(c);
      } else if (c == ']' && !inQuote) {
        inBracket = false;
        sb.write(c);
      } else if (c == '\\' && i + 1 < format.length) {
        sb..write(c)..write(format[i + 1]);
        i++;
      } else if (c == ';' && !inQuote && !inBracket) {
        sections.add(sb.toString());
        sb.clear();
      } else {
        sb.write(c);
      }
    }
    sections.add(sb.toString());
    return sections;
  }
}

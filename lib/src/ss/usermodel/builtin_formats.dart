// port of org.apache.poi.ss.usermodel.BuiltinFormats
//
// Tabela dos formatos numericos embutidos do Excel, por indice (0x00..0x31).
library;

class BuiltinFormats {
  BuiltinFormats._();

  static const List<String> _formats = [
    'General', // 0x00
    '0',
    '0.00',
    '#,##0',
    '#,##0.00',
    '"\$"#,##0_);("\$"#,##0)',
    '"\$"#,##0_);[Red]("\$"#,##0)',
    '"\$"#,##0.00_);("\$"#,##0.00)',
    '"\$"#,##0.00_);[Red]("\$"#,##0.00)',
    '0%',
    '0.00%',
    '0.00E+00',
    '# ?/?',
    '# ??/??',
    'm/d/yy',
    'd-mmm-yy',
    'd-mmm', // 0x10
    'mmm-yy',
    'h:mm AM/PM',
    'h:mm:ss AM/PM',
    'h:mm',
    'h:mm:ss',
    'm/d/yy h:mm',
    'reserved-0x17',
    'reserved-0x18',
    'reserved-0x19',
    'reserved-0x1A',
    'reserved-0x1B',
    'reserved-0x1C',
    'reserved-0x1D',
    'reserved-0x1E',
    'reserved-0x1F',
    'reserved-0x20',
    'reserved-0x21',
    'reserved-0x22',
    'reserved-0x23',
    'reserved-0x24',
    '#,##0_);(#,##0)',
    '#,##0_);[Red](#,##0)',
    '#,##0.00_);(#,##0.00)',
    '#,##0.00_);[Red](#,##0.00)',
    '_(* #,##0_);_(* (#,##0);_(* "-"_);_(@_)',
    '_("\$"* #,##0_);_("\$"* (#,##0);_("\$"* "-"_);_(@_)',
    '_(* #,##0.00_);_(* (#,##0.00);_(* "-"??_);_(@_)',
    '_("\$"* #,##0.00_);_("\$"* (#,##0.00);_("\$"* "-"??_);_(@_)',
    'mm:ss',
    '[h]:mm:ss',
    'mm:ss.0',
    '##0.0E+0',
    '@', // 0x31
  ];

  /// Numero de formatos embutidos definidos.
  static int get count => _formats.length;

  /// Retorna a format string do indice [index], ou null se fora da faixa ou
  /// reservado.
  static String? getBuiltinFormat(int index) {
    if (index < 0 || index >= _formats.length) return null;
    final f = _formats[index];
    return f.startsWith('reserved-') ? null : f;
  }

  /// Retorna o indice de uma format string embutida, ou -1 se nao for embutida.
  static int getBuiltinFormatIndex(String format) {
    final f = format == 'TEXT' ? '@' : format;
    for (var i = 0; i < _formats.length; i++) {
      if (_formats[i] == f) return i;
    }
    return -1;
  }
}

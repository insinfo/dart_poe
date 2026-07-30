// Modelo de pool de estilos HSSF (BIFF8), no mesmo espirito de
// org.apache.poi.xssf.model.StylesTable (lib/src/xssf/model/styles_table.dart)
// porem sobre records binarios BIFF8 (HSSFFontRecord / ExtendedFormatRecord /
// FormatRecord / PaletteRecord) em vez de elementos XML.
//
// Diferenca estrutural chave em relacao ao StylesTable do XSSF: no BIFF8 nao
// existem records separados de "fill" e "border" — esses atributos moram
// embutidos diretamente nos bitfields do proprio ExtendedFormatRecord (XF).
// Por isso o pool aqui tem apenas fonts + formats(customizados) + xfs; um XF
// e a menor unidade de estilo (nao ha necessidade de copy-on-write ao mudar
// fill/border de um HSSFCellStyle, pois cada XF ja e proprio da celula).
library;

import '../../ss/usermodel/builtin_formats.dart';
import '../record/style_records.dart';

/// Paleta padrao de cores do Excel (indices 0x08-0x40), usada quando o
/// workbook nao traz um PaletteRecord customizado. Extraida de
/// org.apache.poi.hssf.util.HSSFColor.HSSFColorPredefined (campo `index`,
/// RGB em 0xRRGGBB). O indice 0x40 (AUTOMATIC) e tratado a parte (cor nula).
const Map<int, int> kDefaultHssfPaletteRgb = {
  0x08: 0x000000, // BLACK
  0x09: 0xFFFFFF, // WHITE
  0x0A: 0xFF0000, // RED
  0x0B: 0x00FF00, // BRIGHT_GREEN
  0x0C: 0x0000FF, // BLUE
  0x0D: 0xFFFF00, // YELLOW
  0x0E: 0xFF00FF, // PINK
  0x0F: 0x00FFFF, // TURQUOISE
  0x10: 0x800000, // DARK_RED
  0x11: 0x008000, // GREEN
  0x12: 0x000080, // DARK_BLUE
  0x13: 0x808000, // DARK_YELLOW
  0x14: 0x800080, // VIOLET
  0x15: 0x008080, // TEAL
  0x16: 0xC0C0C0, // GREY_25_PERCENT
  0x17: 0x808080, // GREY_50_PERCENT
  0x18: 0x9999FF, // CORNFLOWER_BLUE
  0x19: 0x7F0000, // MAROON
  0x1A: 0xFFFFCC, // LEMON_CHIFFON
  0x1C: 0x660066, // ORCHID
  0x1D: 0xFF8080, // CORAL
  0x1E: 0x0066CC, // ROYAL_BLUE
  0x1F: 0xCCCCFF, // LIGHT_CORNFLOWER_BLUE
  0x28: 0x00CCFF, // SKY_BLUE
  0x29: 0xCCFFFF, // LIGHT_TURQUOISE
  0x2A: 0xCCFFCC, // LIGHT_GREEN
  0x2B: 0xFFFF99, // LIGHT_YELLOW
  0x2C: 0x99CCFF, // PALE_BLUE
  0x2D: 0xFF99CC, // ROSE
  0x2E: 0xCC99FF, // LAVENDER
  0x2F: 0xFFCC99, // TAN
  0x30: 0x3366FF, // LIGHT_BLUE
  0x31: 0x33CCCC, // AQUA
  0x32: 0x99CC00, // LIME
  0x33: 0xFFCC00, // GOLD
  0x34: 0xFF9900, // LIGHT_ORANGE
  0x35: 0xFF6600, // ORANGE
  0x36: 0x666699, // BLUE_GREY
  0x37: 0x969696, // GREY_40_PERCENT
  0x38: 0x003366, // DARK_TEAL
  0x39: 0x339966, // SEA_GREEN
  0x3A: 0x003300, // DARK_GREEN
  0x3B: 0x333300, // OLIVE_GREEN
  0x3C: 0x993300, // BROWN
  0x3D: 0x993366, // PLUM
  0x3E: 0x333399, // INDIGO
  0x3F: 0x333333, // GREY_80_PERCENT
};

/// Indice de paleta usado por Excel para "cor automatica" (preto/texto
/// padrao ou "sem preenchimento").
const int kHssfColorAutomatic = 0x40;

class HSSFStylesTable {
  final List<HSSFFontRecord> fonts = [];
  final List<ExtendedFormatRecord> xfs = [];

  /// Apenas os formatos CUSTOMIZADOS (os embutidos vem de [BuiltinFormats]
  /// e nao sao armazenados aqui, assim como no StylesTable do XSSF).
  final List<FormatRecord> formats = [];

  /// Paleta customizada (record 0x0092), se o workbook definir uma. Quando
  /// null, cores indexadas resolvem para a paleta padrao ([kDefaultHssfPaletteRgb]).
  PaletteRecord? palette;

  int _nextCustomFormatIndex = 164; // 0xA4, mesma convencao do OOXML

  HSSFStylesTable();

  /// Inicializa os defaults minimos exigidos pelo Excel: 1 fonte, 15 XFs de
  /// "estilo" embutidos (indices 0-14, exigidos pelo formato BIFF8) e 1 XF de
  /// celula "Normal" no indice 15 (0x000F) — o mesmo valor usado como
  /// xfIndex padrao em CellRecord (lib/src/hssf/record/cell_records.dart).
  factory HSSFStylesTable.createDefault() {
    final t = HSSFStylesTable();
    t.fonts.add(HSSFFontRecord()); // font 0 = default (Arial 10pt)

    for (var i = 0; i < 15; i++) {
      final styleXf = ExtendedFormatRecord()
        ..isStyleXf = true
        ..parentIndex = ExtendedFormatRecord.noParent;
      t.xfs.add(styleXf);
    }

    // XF 15 (0x000F): xf de celula padrao ("Normal"), filho do xf de estilo 0.
    t.xfs.add(ExtendedFormatRecord()..parentIndex = 0);

    return t;
  }

  // ---- formato numerico ----

  String formatString(int numFmtId) {
    for (final f in formats) {
      if (f.indexCode == numFmtId) return f.formatString;
    }
    return BuiltinFormats.getBuiltinFormat(numFmtId) ?? 'General';
  }

  /// Resolve (criando se necessario) o indice de formato numerico para
  /// [format], reaproveitando indices embutidos ou ja registrados.
  int putFormat(String format) {
    final builtin = BuiltinFormats.getBuiltinFormatIndex(format);
    if (builtin >= 0) return builtin;
    for (final f in formats) {
      if (f.formatString == format) return f.indexCode;
    }
    final id = _nextCustomFormatIndex++;
    formats.add(FormatRecord(indexCode: id, formatString: format));
    return id;
  }

  // ---- pools (dedup) ----

  int putFont(HSSFFontRecord f) {
    for (var i = 0; i < fonts.length; i++) {
      if (fonts[i].key() == f.key()) return i;
    }
    fonts.add(f);
    return fonts.length - 1;
  }

  /// Reaproveita um XF existente com bytes identicos, ou adiciona [xf] como
  /// uma nova entrada e retorna seu indice.
  int putXf(ExtendedFormatRecord xf) {
    for (var i = 0; i < xfs.length; i++) {
      if (xfs[i].key() == xf.key()) return i;
    }
    xfs.add(xf);
    return xfs.length - 1;
  }

  /// Cria um XF de celula novo (filho do xf de estilo 0) e retorna seu indice.
  int createXf() {
    xfs.add(ExtendedFormatRecord()..parentIndex = 0);
    return xfs.length - 1;
  }

  // ---- resolucao de cores indexadas ----

  static String _toArgbHex(int r, int g, int b) {
    String h2(int v) => (v & 0xFF).toRadixString(16).padLeft(2, '0');
    return ('FF${h2(r)}${h2(g)}${h2(b)}').toUpperCase();
  }

  static int _parseArgbToRgbInt(String argb) {
    var s = argb.startsWith('#') ? argb.substring(1) : argb;
    if (s.length == 8) s = s.substring(2); // descarta alpha
    return int.parse(s, radix: 16);
  }

  /// Resolve um indice de paleta BIFF8 para uma string ARGB hex (ex.:
  /// 'FFFF0000'), ou null se for indice automatico/desconhecido.
  String? colorArgbForIndex(int index) {
    if (index == kHssfColorAutomatic) return null;
    final pal = palette;
    if (pal != null) {
      final i = index - PaletteRecord.firstColorIndex;
      if (i >= 0 && i < pal.colors.length) {
        final c = pal.colors[i];
        return _toArgbHex(c.red, c.green, c.blue);
      }
    }
    final rgb = kDefaultHssfPaletteRgb[index];
    if (rgb == null) return null;
    return _toArgbHex((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
  }

  /// Resolve uma cor ARGB hex para um indice de paleta BIFF8, criando (ou
  /// sobrescrevendo o primeiro slot customizavel de) um PaletteRecord se a
  /// cor nao existir nem na paleta customizada nem na padrao.
  int paletteIndexForColorArgb(String argb) {
    final rgb = _parseArgbToRgbInt(argb);

    final pal = palette;
    if (pal != null) {
      for (var i = 0; i < pal.colors.length; i++) {
        if (pal.colors[i].rgbInt == rgb) return PaletteRecord.firstColorIndex + i;
      }
    }

    for (final e in kDefaultHssfPaletteRgb.entries) {
      if (e.value == rgb) return e.key;
    }

    // Cor customizada sem correspondencia: registra/atualiza um PaletteRecord.
    final p = palette ??= PaletteRecord(
      colors: List.generate(PaletteRecord.standardPaletteSize, (i) {
        final defaultRgb = kDefaultHssfPaletteRgb[PaletteRecord.firstColorIndex + i] ?? 0x000000;
        return PaletteColor(
          (defaultRgb >> 16) & 0xFF,
          (defaultRgb >> 8) & 0xFF,
          defaultRgb & 0xFF,
        );
      }),
    );
    p.colors[0] = PaletteColor((rgb >> 16) & 0xFF, (rgb >> 8) & 0xFF, rgb & 0xFF);
    return PaletteRecord.firstColorIndex;
  }
}

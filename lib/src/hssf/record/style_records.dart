// Port of org.apache.poi.hssf.record.FontRecord, ExtendedFormatRecord,
// FormatRecord, PaletteRecord e StyleRecord (records de estilo BIFF8).
//
// NOTA: a classe de fonte BIFF e chamada aqui de [HSSFFontRecord] (em vez de
// "FontRecord") para nao colidir com a classe `FontRecord` ja existente em
// lib/src/xssf/model/styles_table.dart (o pool de fontes do formato XSSF,
// baseado em XML). Sao modelos independentes: este arquivo manipula bytes
// BIFF8 crus; aquele serializa/parseia elementos <font> do styles.xml.
library;

import '../../common/io/biff_string_util.dart';
import '../../common/io/little_endian_output.dart';
import '../../ss/usermodel/border_style.dart';
import '../../ss/usermodel/fill_pattern_type.dart';
import '../../ss/usermodel/horizontal_alignment.dart';
import '../../ss/usermodel/vertical_alignment.dart';
import 'record.dart';
import 'record_input_stream.dart';

bool _isUnicode(String s) => s.codeUnits.any((c) => c > 0xFF);

/// Retorna `values[index]` se dentro da faixa, senao [fallback]. Usado para
/// decodificar campos bit-packed que, em teoria, podem conter valores fora do
/// intervalo definido (arquivos malformados ou reservados) sem lancar.
T _enumAt<T>(List<T> values, int index, T fallback) =>
    (index >= 0 && index < values.length) ? values[index] : fallback;

int _getBits(int value, int mask) {
  if (mask == 0) return 0;
  var shift = 0;
  var m = mask;
  while ((m & 1) == 0) {
    m >>= 1;
    shift++;
  }
  return (value & mask) >> shift;
}

int _setBits(int value, int mask, int bits) {
  if (mask == 0) return value;
  var shift = 0;
  var m = mask;
  while ((m & 1) == 0) {
    m >>= 1;
    shift++;
  }
  return (value & ~mask) | ((bits << shift) & mask);
}

/// FONT (sid 0x0031): fonte de celula BIFF8.
///
/// Layout (`org.apache.poi.hssf.record.FontRecord`):
/// height(2) attributes(2) colorPaletteIndex(2) boldWeight(2)
/// superSubScript(2) underline(1) family(1) charset(1) zero(1)
/// fontNameLen(1) unicodeFlag(1) fontName(fontNameLen * 1 ou 2 bytes).
class HSSFFontRecord extends Record {
  static const int recordSid = 0x0031;

  /// Peso "normal" de fonte (nao-negrito) para [boldWeight].
  static const int boldWeightNormal = 0x190; // 400
  /// Peso "negrito" de fonte para [boldWeight].
  static const int boldWeightBold = 0x2BC; // 700

  /// Indice de cor da paleta usado para "cor automatica".
  static const int colorNormal = 0x7FFF;

  /// Altura da fonte em vigesimos de ponto (1/20 pt).
  int height;

  /// bitfield bruto (offset 2): italic(0x02) strikeout(0x08)
  /// macOutline(0x10) macShadow(0x20). Bits 0,2,6,7 sao reservados (devem
  /// ser 0) mas sao preservados verbatim para fidelidade de round-trip.
  int attributes;

  int colorPaletteIndex;
  int boldWeight;

  /// SS_NONE=0, SS_SUPER=1, SS_SUB=2.
  int superSubScript;

  /// U_NONE=0, U_SINGLE=1, U_DOUBLE=2, U_SINGLE_ACCOUNTING=0x21,
  /// U_DOUBLE_ACCOUNTING=0x22.
  int underline;

  int family;
  int charset;
  String fontName;

  HSSFFontRecord({
    this.height = 200, // 10pt
    this.attributes = 0,
    this.colorPaletteIndex = colorNormal,
    this.boldWeight = boldWeightNormal,
    this.superSubScript = 0,
    this.underline = 0,
    this.family = 0,
    this.charset = 0,
    this.fontName = 'Arial',
  });

  HSSFFontRecord clone() => HSSFFontRecord(
        height: height,
        attributes: attributes,
        colorPaletteIndex: colorPaletteIndex,
        boldWeight: boldWeight,
        superSubScript: superSubScript,
        underline: underline,
        family: family,
        charset: charset,
        fontName: fontName,
      );

  /// Chave de deduplicacao (usada por HSSFStylesTable.putFont).
  String key() =>
      '$height|$attributes|$colorPaletteIndex|$boldWeight|$superSubScript|$underline|$family|$charset|$fontName';

  bool get italic => (attributes & 0x02) != 0;
  set italic(bool v) => attributes = v ? (attributes | 0x02) : (attributes & ~0x02);

  bool get strikeout => (attributes & 0x08) != 0;
  set strikeout(bool v) => attributes = v ? (attributes | 0x08) : (attributes & ~0x08);

  bool get macOutline => (attributes & 0x10) != 0;
  set macOutline(bool v) => attributes = v ? (attributes | 0x10) : (attributes & ~0x10);

  bool get macShadow => (attributes & 0x20) != 0;
  set macShadow(bool v) => attributes = v ? (attributes | 0x20) : (attributes & ~0x20);

  bool get bold => boldWeight >= boldWeightBold;
  set bold(bool v) => boldWeight = v ? boldWeightBold : boldWeightNormal;

  factory HSSFFontRecord.parse(RecordInputStream ris) {
    final h = ris.readUShort();
    final attrs = ris.readUShort();
    final color = ris.readUShort();
    final bw = ris.readUShort();
    final ss = ris.readUShort();
    final u = ris.readUByte();
    final fam = ris.readUByte();
    final cs = ris.readUByte();
    ris.readUByte(); // field_9_zero (reservado, deve ser 0)
    final len = ris.readUByte();
    final name = BiffStringUtil.readUnicodeStringWithCount(ris, len);
    if (ris.available > 0) ris.readRemainder();
    return HSSFFontRecord(
      height: h,
      attributes: attrs,
      colorPaletteIndex: color,
      boldWeight: bw,
      superSubScript: ss,
      underline: u,
      family: fam,
      charset: cs,
      fontName: name,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 16 + (_isUnicode(fontName) ? fontName.length * 2 : fontName.length);

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(height);
    out.writeShort(attributes);
    out.writeShort(colorPaletteIndex);
    out.writeShort(boldWeight);
    out.writeShort(superSubScript);
    out.writeByte(underline);
    out.writeByte(family);
    out.writeByte(charset);
    out.writeByte(0); // zero reservado
    out.writeByte(fontName.length);
    BiffStringUtil.writeUnicodeStringFlagAndChars(out, fontName);
  }
}

/// XF / ExtendedFormatRecord (sid 0x00E0): formato completo de celula BIFF8.
///
/// 20 bytes fixos: fontIndex(2) formatIndex(2) cellOptions(2)
/// alignmentOptions(2) indentionOptions(2) borderOptions(2) paletteOptions(2)
/// adtlPaletteOptions(4) fillPaletteOptions(2).
///
/// Os bitfields sao mantidos como inteiros brutos (fiel ao layout de bytes)
/// com getters/setters tipados (enums de ss/usermodel) para uso pratico —
/// os nomes/agrupamentos dos campos nao precisam bater com os nomes Java,
/// mas o layout serializado bate exatamente com o BIFF8 real.
class ExtendedFormatRecord extends Record {
  static const int recordSid = 0x00E0;

  /// Valor sentinela de [parentIndex] quando este XF nao tem pai (registro
  /// de estilo raiz). Corresponde a NULL = 0xFFF0 (o campo cru inteiro),
  /// ou seja 0xFFF apos o shift de 4 bits.
  static const int noParent = 0xFFF;

  int fontIndex;
  int formatIndex;

  /// offset 4: locked(0x0001) hidden(0x0002) xfType(0x0004) prefix123(0x0008)
  /// parentIndex(0xFFF0).
  int cellOptions;

  /// offset 6: alignment(0x0007) wrapText(0x0008) verticalAlignment(0x0070)
  /// justifyLast(0x0080) rotation(0xFF00).
  int alignmentOptions;

  /// offset 8: indent(0x000F) shrinkToFit(0x0010) mergeCells(0x0020)
  /// readingOrder(0x00C0) indentNotParent*(0x0400..0x8000).
  int indentionOptions;

  /// offset 10: borderLeft(0x000F) borderRight(0x00F0) borderTop(0x0F00)
  /// borderBottom(0xF000).
  int borderOptions;

  /// offset 12: leftBorderColor(0x007F) rightBorderColor(0x3F80)
  /// diagonalDirection(0xC000).
  int paletteOptions;

  /// offset 14 (32 bits): topBorderColor(0x7F) bottomBorderColor(0x3F80)
  /// diagonalBorderColor(0x1FC000) diagonalLineStyle(0x01E00000)
  /// fillPattern(0xFC000000).
  int adtlPaletteOptions;

  /// offset 18: fillForegroundColor(0x007F) fillBackgroundColor(0x3F80).
  int fillPaletteOptions;

  ExtendedFormatRecord({
    this.fontIndex = 0,
    this.formatIndex = 0,
    this.cellOptions = 0,
    this.alignmentOptions = 0,
    this.indentionOptions = 0,
    this.borderOptions = 0,
    this.paletteOptions = 0,
    this.adtlPaletteOptions = 0,
    this.fillPaletteOptions = 0,
  });

  ExtendedFormatRecord clone() => ExtendedFormatRecord(
        fontIndex: fontIndex,
        formatIndex: formatIndex,
        cellOptions: cellOptions,
        alignmentOptions: alignmentOptions,
        indentionOptions: indentionOptions,
        borderOptions: borderOptions,
        paletteOptions: paletteOptions,
        adtlPaletteOptions: adtlPaletteOptions,
        fillPaletteOptions: fillPaletteOptions,
      );

  /// Chave de deduplicacao (usada por HSSFStylesTable.putXf).
  String key() =>
      '$fontIndex|$formatIndex|$cellOptions|$alignmentOptions|$indentionOptions|$borderOptions|$paletteOptions|$adtlPaletteOptions|$fillPaletteOptions';

  // ---- cell options (offset 4) ----

  bool get locked => _getBits(cellOptions, 0x0001) != 0;
  set locked(bool v) => cellOptions = _setBits(cellOptions, 0x0001, v ? 1 : 0);

  bool get hidden => _getBits(cellOptions, 0x0002) != 0;
  set hidden(bool v) => cellOptions = _setBits(cellOptions, 0x0002, v ? 1 : 0);

  /// false = XF_CELL (formato de celula), true = XF_STYLE (formato de estilo).
  bool get isStyleXf => _getBits(cellOptions, 0x0004) != 0;
  set isStyleXf(bool v) => cellOptions = _setBits(cellOptions, 0x0004, v ? 1 : 0);

  bool get prefix123 => _getBits(cellOptions, 0x0008) != 0;
  set prefix123(bool v) => cellOptions = _setBits(cellOptions, 0x0008, v ? 1 : 0);

  int get parentIndex => _getBits(cellOptions, 0xFFF0);
  set parentIndex(int v) => cellOptions = _setBits(cellOptions, 0xFFF0, v);

  // ---- alignment options (offset 6) ----

  HorizontalAlignment get alignment =>
      _enumAt(HorizontalAlignment.values, _getBits(alignmentOptions, 0x0007), HorizontalAlignment.general);
  set alignment(HorizontalAlignment v) =>
      alignmentOptions = _setBits(alignmentOptions, 0x0007, v.index);

  bool get wrapText => _getBits(alignmentOptions, 0x0008) != 0;
  set wrapText(bool v) => alignmentOptions = _setBits(alignmentOptions, 0x0008, v ? 1 : 0);

  VerticalAlignment get verticalAlignment =>
      _enumAt(VerticalAlignment.values, _getBits(alignmentOptions, 0x0070), VerticalAlignment.bottom);
  set verticalAlignment(VerticalAlignment v) =>
      alignmentOptions = _setBits(alignmentOptions, 0x0070, v.index);

  bool get justifyLast => _getBits(alignmentOptions, 0x0080) != 0;
  set justifyLast(bool v) => alignmentOptions = _setBits(alignmentOptions, 0x0080, v ? 1 : 0);

  /// Grau de rotacao (0-255; 255 = texto vertical empilhado).
  int get rotation => _getBits(alignmentOptions, 0xFF00);
  set rotation(int v) => alignmentOptions = _setBits(alignmentOptions, 0xFF00, v);

  // ---- indention options (offset 8) ----

  int get indent => _getBits(indentionOptions, 0x000F);
  set indent(int v) => indentionOptions = _setBits(indentionOptions, 0x000F, v);

  bool get shrinkToFit => _getBits(indentionOptions, 0x0010) != 0;
  set shrinkToFit(bool v) => indentionOptions = _setBits(indentionOptions, 0x0010, v ? 1 : 0);

  bool get mergeCells => _getBits(indentionOptions, 0x0020) != 0;
  set mergeCells(bool v) => indentionOptions = _setBits(indentionOptions, 0x0020, v ? 1 : 0);

  /// 0=Context, 1=LTR, 2=RTL.
  int get readingOrder => _getBits(indentionOptions, 0x00C0);
  set readingOrder(int v) => indentionOptions = _setBits(indentionOptions, 0x00C0, v);

  // ---- border style nibbles (offset 10) ----
  // BorderStyle.values esta na mesma ordem dos codigos BIFF8
  // (NONE=0..SLANTED_DASH_DOT=0xD), entao o indice do enum bate com o nibble.

  BorderStyle get borderLeft =>
      _enumAt(BorderStyle.values, _getBits(borderOptions, 0x000F), BorderStyle.none);
  set borderLeft(BorderStyle v) => borderOptions = _setBits(borderOptions, 0x000F, v.index);

  BorderStyle get borderRight =>
      _enumAt(BorderStyle.values, _getBits(borderOptions, 0x00F0), BorderStyle.none);
  set borderRight(BorderStyle v) => borderOptions = _setBits(borderOptions, 0x00F0, v.index);

  BorderStyle get borderTop =>
      _enumAt(BorderStyle.values, _getBits(borderOptions, 0x0F00), BorderStyle.none);
  set borderTop(BorderStyle v) => borderOptions = _setBits(borderOptions, 0x0F00, v.index);

  BorderStyle get borderBottom =>
      _enumAt(BorderStyle.values, _getBits(borderOptions, 0xF000), BorderStyle.none);
  set borderBottom(BorderStyle v) => borderOptions = _setBits(borderOptions, 0xF000, v.index);

  // ---- palette options (offset 12) ----

  int get leftBorderColor => _getBits(paletteOptions, 0x007F);
  set leftBorderColor(int v) => paletteOptions = _setBits(paletteOptions, 0x007F, v);

  int get rightBorderColor => _getBits(paletteOptions, 0x3F80);
  set rightBorderColor(int v) => paletteOptions = _setBits(paletteOptions, 0x3F80, v);

  /// 0=nenhuma, 1=descendente, 2=ascendente, 3=ambas.
  int get diagonalDirection => _getBits(paletteOptions, 0xC000);
  set diagonalDirection(int v) => paletteOptions = _setBits(paletteOptions, 0xC000, v);

  // ---- adtl palette options (offset 14, 32 bits) ----

  int get topBorderColor => _getBits(adtlPaletteOptions, 0x0000007F);
  set topBorderColor(int v) => adtlPaletteOptions = _setBits(adtlPaletteOptions, 0x0000007F, v);

  int get bottomBorderColor => _getBits(adtlPaletteOptions, 0x00003F80);
  set bottomBorderColor(int v) => adtlPaletteOptions = _setBits(adtlPaletteOptions, 0x00003F80, v);

  int get diagonalBorderColor => _getBits(adtlPaletteOptions, 0x001FC000);
  set diagonalBorderColor(int v) => adtlPaletteOptions = _setBits(adtlPaletteOptions, 0x001FC000, v);

  int get diagonalLineStyle => _getBits(adtlPaletteOptions, 0x01E00000);
  set diagonalLineStyle(int v) => adtlPaletteOptions = _setBits(adtlPaletteOptions, 0x01E00000, v);

  // FillPatternType.values esta na mesma ordem dos codigos BIFF8
  // (NO_FILL=0..DIAMONDS=16), entao o indice do enum bate com o campo cru.
  FillPatternType get fillPattern =>
      _enumAt(FillPatternType.values, _getBits(adtlPaletteOptions, 0xFC000000), FillPatternType.noFill);
  set fillPattern(FillPatternType v) =>
      adtlPaletteOptions = _setBits(adtlPaletteOptions, 0xFC000000, v.index);

  // ---- fill palette options (offset 18) ----

  int get fillForegroundColor => _getBits(fillPaletteOptions, 0x007F);
  set fillForegroundColor(int v) => fillPaletteOptions = _setBits(fillPaletteOptions, 0x007F, v);

  int get fillBackgroundColor => _getBits(fillPaletteOptions, 0x3F80);
  set fillBackgroundColor(int v) => fillPaletteOptions = _setBits(fillPaletteOptions, 0x3F80, v);

  factory ExtendedFormatRecord.parse(RecordInputStream ris) {
    final fi = ris.readUShort();
    final fmt = ris.readUShort();
    final cellOpts = ris.readUShort();
    final alignOpts = ris.readUShort();
    final indentOpts = ris.readUShort();
    final borderOpts = ris.readUShort();
    final paletteOpts = ris.readUShort();
    final adtlOpts = ris.readInt();
    final fillOpts = ris.readUShort();
    if (ris.available > 0) ris.readRemainder();
    return ExtendedFormatRecord(
      fontIndex: fi,
      formatIndex: fmt,
      cellOptions: cellOpts,
      alignmentOptions: alignOpts,
      indentionOptions: indentOpts,
      borderOptions: borderOpts,
      paletteOptions: paletteOpts,
      adtlPaletteOptions: adtlOpts,
      fillPaletteOptions: fillOpts,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 20;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(fontIndex);
    out.writeShort(formatIndex);
    out.writeShort(cellOptions);
    out.writeShort(alignmentOptions);
    out.writeShort(indentionOptions);
    out.writeShort(borderOptions);
    out.writeShort(paletteOptions);
    out.writeInt(adtlPaletteOptions);
    out.writeShort(fillPaletteOptions);
  }
}

/// FORMAT (sid 0x041E): codigo de formato numerico customizado.
///
/// indexCode(2) strLen(2) hasMultibyteFlag(1) formatString(strLen * 1 ou 2).
class FormatRecord extends Record {
  static const int recordSid = 0x041E;

  int indexCode;
  String formatString;

  FormatRecord({required this.indexCode, required this.formatString});

  factory FormatRecord.parse(RecordInputStream ris) {
    final idx = ris.readUShort();
    final len = ris.readUShort();
    final str = BiffStringUtil.readUnicodeStringWithCount(ris, len);
    if (ris.available > 0) ris.readRemainder();
    return FormatRecord(indexCode: idx, formatString: str);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 5 + (_isUnicode(formatString) ? formatString.length * 2 : formatString.length);

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(indexCode);
    out.writeShort(formatString.length);
    BiffStringUtil.writeUnicodeStringFlagAndChars(out, formatString);
  }
}

/// Uma cor RGB de 3 bytes dentro de um [PaletteRecord].
class PaletteColor {
  int red;
  int green;
  int blue;
  PaletteColor(this.red, this.green, this.blue);

  int get rgbInt => ((red & 0xFF) << 16) | ((green & 0xFF) << 8) | (blue & 0xFF);
}

/// PALETTE (sid 0x0092): paleta de cores customizada (sobrescreve as 56
/// cores padrao do Excel a partir do indice 0x8).
///
/// numColors(2) [red(1) green(1) blue(1) unused(1)]*numColors.
class PaletteRecord extends Record {
  static const int recordSid = 0x0092;

  /// Indice de paleta do primeiro elemento de [colors] (0x00-0x07 sao as
  /// 8 cores fixas do sistema, nao armazenadas neste record).
  static const int firstColorIndex = 0x8;

  static const int standardPaletteSize = 56;

  final List<PaletteColor> colors;

  PaletteRecord({List<PaletteColor>? colors}) : colors = colors ?? [];

  factory PaletteRecord.parse(RecordInputStream ris) {
    final n = ris.readUShort();
    final list = <PaletteColor>[];
    for (var i = 0; i < n; i++) {
      final r = ris.readUByte();
      final g = ris.readUByte();
      final b = ris.readUByte();
      ris.readUByte(); // unused
      list.add(PaletteColor(r, g, b));
    }
    if (ris.available > 0) ris.readRemainder();
    return PaletteRecord(colors: list);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 2 + colors.length * 4;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(colors.length);
    for (final c in colors) {
      out.writeByte(c.red);
      out.writeByte(c.green);
      out.writeByte(c.blue);
      out.writeByte(0); // unused
    }
  }
}

/// STYLE (sid 0x0293): nome de estilo nomeado ("Normal", "RowLevel_1", etc.)
/// associado a um XF.
///
/// offset 0 (2 bytes): xfIndex(0x0FFF) | isBuiltin(0x8000).
/// Se builtin (4 bytes total): builtinStyleId(1) outlineStyleLevel(1).
/// Se nao-builtin (variavel): nameLen(2) hasMultibyteFlag(1) name(nameLen).
class StyleRecord extends Record {
  static const int recordSid = 0x0293;

  int xfIndex;
  bool isBuiltin;
  int builtinStyleId;
  int outlineStyleLevel;
  String name;

  StyleRecord.builtin({
    required this.xfIndex,
    required this.builtinStyleId,
    this.outlineStyleLevel = 0,
  })  : isBuiltin = true,
        name = '';

  StyleRecord.user({
    required this.xfIndex,
    required this.name,
  })  : isBuiltin = false,
        builtinStyleId = 0,
        outlineStyleLevel = 0;

  factory StyleRecord.parse(RecordInputStream ris) {
    final raw = ris.readUShort();
    final xfIdx = raw & 0x0FFF;
    final builtin = (raw & 0x8000) != 0;
    if (builtin) {
      final id = ris.readUByte();
      final level = ris.readUByte();
      if (ris.available > 0) ris.readRemainder();
      return StyleRecord.builtin(xfIndex: xfIdx, builtinStyleId: id, outlineStyleLevel: level);
    }
    final len = ris.readUShort();
    final name = BiffStringUtil.readUnicodeStringWithCount(ris, len);
    if (ris.available > 0) ris.readRemainder();
    return StyleRecord.user(xfIndex: xfIdx, name: name);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => isBuiltin
      ? 4
      : 2 + 3 + (_isUnicode(name) ? name.length * 2 : name.length);

  @override
  void serializeValue(LittleEndianOutput out) {
    var raw = xfIndex & 0x0FFF;
    if (isBuiltin) raw |= 0x8000;
    out.writeShort(raw);
    if (isBuiltin) {
      out.writeByte(builtinStyleId);
      out.writeByte(outlineStyleLevel);
    } else {
      out.writeShort(name.length);
      BiffStringUtil.writeUnicodeStringFlagAndChars(out, name);
    }
  }
}

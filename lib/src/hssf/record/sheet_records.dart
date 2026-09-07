// Port of org.apache.poi.hssf.record (MergeCellsRecord, ColumnInfoRecord,
// DefaultColWidthRecord, WindowTwoRecord, PaneRecord)
library;

import '../../common/io/little_endian_output.dart';
import '../../ss/util/cell_range_address.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// MERGECELLS (0x00E5): define regioes retangulares de celulas mescladas.
///
/// Layout BIFF8:
/// nRegions (2 bytes)
/// [rwFirst(2) rwLast(2) colFirst(2) colLast(2)] * nRegions (8 bytes cada)
class MergeCellsRecord extends Record {
  static const int recordSid = 0x00E5;

  final List<CellRangeAddress> regions;

  MergeCellsRecord([List<CellRangeAddress>? regions])
      : regions = regions ?? [];

  factory MergeCellsRecord.parse(RecordInputStream ris) {
    final count = ris.readUShort();
    final list = <CellRangeAddress>[];
    for (var i = 0; i < count; i++) {
      if (ris.available < 8) break;
      final firstRow = ris.readUShort();
      final lastRow = ris.readUShort();
      final firstCol = ris.readUShort();
      final lastCol = ris.readUShort();
      list.add(CellRangeAddress(firstRow, lastRow, firstCol, lastCol));
    }
    if (ris.available > 0) ris.readRemainder();
    return MergeCellsRecord(list);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 2 + 8 * regions.length;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(regions.length);
    for (final r in regions) {
      out.writeShort(r.firstRow);
      out.writeShort(r.lastRow);
      out.writeShort(r.firstCol);
      out.writeShort(r.lastCol);
    }
  }
}

/// COLINFO (0x007D): define largura e estilizacao para um intervalo de colunas.
///
/// Layout BIFF8:
/// colFirst(2) colLast(2) colWidth(2, 1/256 carac) ixfe(2) grbit(2) reserved(2) = 12 bytes
class ColumnInfoRecord extends Record {
  static const int recordSid = 0x007D;

  int firstCol;
  int lastCol;
  int colWidth; // em 1/256 de caractere
  int xfIndex;
  int options;
  int reserved;

  ColumnInfoRecord({
    required this.firstCol,
    required this.lastCol,
    this.colWidth = 256 * 8, // ~8 caracteres
    this.xfIndex = 0x000F,
    this.options = 2,
    this.reserved = 2,
  });

  factory ColumnInfoRecord.parse(RecordInputStream ris) {
    final fc = ris.readUShort();
    final lc = ris.readUShort();
    final cw = ris.readUShort();
    final xf = ris.readUShort();
    final opt = ris.readUShort();
    var res = 2;
    if (ris.available >= 2) {
      res = ris.readUShort();
    } else if (ris.available == 1) {
      res = ris.readUByte();
    }
    if (ris.available > 0) ris.readRemainder();

    return ColumnInfoRecord(
      firstCol: fc,
      lastCol: lc,
      colWidth: cw,
      xfIndex: xf,
      options: opt,
      reserved: res,
    );
  }

  bool get hidden => (options & 0x01) != 0;
  set hidden(bool val) {
    options = val ? (options | 0x01) : (options & ~0x01);
  }

  bool get collapsed => (options & 0x1000) != 0;
  set collapsed(bool val) {
    options = val ? (options | 0x1000) : (options & ~0x1000);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 12;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(firstCol);
    out.writeShort(lastCol);
    out.writeShort(colWidth);
    out.writeShort(xfIndex);
    out.writeShort(options);
    out.writeShort(reserved);
  }
}

/// DEFCOLWIDTH (0x0055): largura padrao de colunas em caracteres (2 bytes).
class DefaultColWidthRecord extends Record {
  static const int recordSid = 0x0055;
  static const int defaultWidthInChars = 8;

  int width; // em caracteres

  DefaultColWidthRecord([this.width = defaultWidthInChars]);

  factory DefaultColWidthRecord.parse(RecordInputStream ris) {
    final w = ris.readUShort();
    if (ris.available > 0) ris.readRemainder();
    return DefaultColWidthRecord(w);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 2;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(width);
  }
}

/// WINDOW2 (0x023E): configuracoes visuais da janela da planilha no BIFF8 (18 bytes).
class WindowTwoRecord extends Record {
  static const int recordSid = 0x023E;

  int options;
  int topRow;
  int leftCol;
  int headerColor;
  int pageBreakZoom;
  int normalZoom;
  int reserved;

  WindowTwoRecord({
    this.options = 0x06B6, // formulas=0, gridlines=1, headings=1, zeros=1, defaultHeader=1, active=1
    this.topRow = 0,
    this.leftCol = 0,
    this.headerColor = 0x00000040,
    this.pageBreakZoom = 0,
    this.normalZoom = 0,
    this.reserved = 0,
  });

  factory WindowTwoRecord.parse(RecordInputStream ris) {
    final opt = ris.readUShort();
    final tr = ris.readShort();
    final lc = ris.readShort();
    final hc = ris.readInt();
    final pbz = ris.available >= 2 ? ris.readShort() : 0;
    final nz = ris.available >= 2 ? ris.readShort() : 0;
    final res = ris.available >= 4 ? ris.readInt() : 0;
    if (ris.available > 0) ris.readRemainder();

    return WindowTwoRecord(
      options: opt,
      topRow: tr,
      leftCol: lc,
      headerColor: hc,
      pageBreakZoom: pbz,
      normalZoom: nz,
      reserved: res,
    );
  }

  bool get displayGridlines => (options & 0x02) != 0;
  set displayGridlines(bool v) {
    options = v ? (options | 0x02) : (options & ~0x02);
  }

  bool get displayRowColHeadings => (options & 0x04) != 0;
  set displayRowColHeadings(bool v) {
    options = v ? (options | 0x04) : (options & ~0x04);
  }

  bool get freezePanes => (options & 0x08) != 0;
  set freezePanes(bool v) {
    options = v ? (options | 0x08) : (options & ~0x08);
  }

  bool get isSelected => (options & 0x200) != 0;
  set isSelected(bool v) {
    options = v ? (options | 0x200) : (options & ~0x200);
  }

  bool get isActive => (options & 0x400) != 0;
  set isActive(bool v) {
    options = v ? (options | 0x400) : (options & ~0x400);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 18;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(options);
    out.writeShort(topRow);
    out.writeShort(leftCol);
    out.writeInt(headerColor);
    out.writeShort(pageBreakZoom);
    out.writeShort(normalZoom);
    out.writeInt(reserved);
  }
}

/// PANE (0x0041): descreve a divisao e congelamento de paineis (10 bytes).
class PaneRecord extends Record {
  static const int recordSid = 0x0041;

  int x; // colunas de divisao
  int y; // linhas de divisao
  int topRow; // primeira linha visivel no painel inferior
  int leftColumn; // primeira coluna visivel no painel direito
  int activePane; // 0=lower right, 1=upper right, 2=lower left, 3=upper left

  PaneRecord({
    this.x = 0,
    this.y = 0,
    this.topRow = 0,
    this.leftColumn = 0,
    this.activePane = 3,
  });

  factory PaneRecord.parse(RecordInputStream ris) {
    final px = ris.readShort();
    final py = ris.readShort();
    final tr = ris.readShort();
    final lc = ris.readShort();
    final ap = ris.readShort();
    if (ris.available > 0) ris.readRemainder();

    return PaneRecord(
      x: px,
      y: py,
      topRow: tr,
      leftColumn: lc,
      activePane: ap,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 10;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(x);
    out.writeShort(y);
    out.writeShort(topRow);
    out.writeShort(leftColumn);
    out.writeShort(activePane);
  }
}

/// AUTOFILTERINFO (0x009D): especifica o numero de colunas com setas de autofiltro na planilha.
class AutoFilterInfoRecord extends Record {
  static const int recordSid = 0x009D;

  int numEntries;

  AutoFilterInfoRecord([this.numEntries = 0]);

  factory AutoFilterInfoRecord.parse(RecordInputStream ris) {
    final num = ris.readShort();
    if (ris.available > 0) ris.readRemainder();
    return AutoFilterInfoRecord(num);
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 2;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(numEntries);
  }
}


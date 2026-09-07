// Port of org.apache.poi.hssf.record.PrintSetupRecord, Margin records, and PageBreak records
library;

import '../../common/io/little_endian_output.dart';
import '../../ss/usermodel/print_setup.dart';
import 'record.dart';
import 'record_input_stream.dart';

/// SETUP (0x00A1): Configuração de impressão da planilha em BIFF8.
class PrintSetupRecord extends Record {
  static const int recordSid = 0x00A1;

  int paperSize;
  int scale;
  int pageStart;
  int fitWidth;
  int fitHeight;
  int options;
  int hResolution;
  int vResolution;
  double headerMargin;
  double footerMargin;
  int copies;

  PrintSetupRecord({
    this.paperSize = PaperSize.a4,
    this.scale = 100,
    this.pageStart = 1,
    this.fitWidth = 1,
    this.fitHeight = 1,
    this.options = 0x02, // landscape default off, bit 1 = 0
    this.hResolution = 300,
    this.vResolution = 300,
    this.headerMargin = 0.3,
    this.footerMargin = 0.3,
    this.copies = 1,
  });

  bool get landscape => (options & 0x02) != 0;
  set landscape(bool ls) {
    if (ls) {
      options |= 0x02;
    } else {
      options &= ~0x02;
    }
  }

  factory PrintSetupRecord.parse(RecordInputStream ris) {
    final ps = ris.readShort();
    final scale = ris.readShort();
    final pageStart = ris.readShort();
    final fitW = ris.readShort();
    final fitH = ris.readShort();
    final opts = ris.readShort();
    final hRes = ris.readShort();
    final vRes = ris.readShort();
    final hMargin = ris.readDouble();
    final fMargin = ris.readDouble();
    final copies = ris.readShort();
    if (ris.available > 0) ris.readRemainder();
    return PrintSetupRecord(
      paperSize: ps,
      scale: scale,
      pageStart: pageStart,
      fitWidth: fitW,
      fitHeight: fitH,
      options: opts,
      hResolution: hRes,
      vResolution: vRes,
      headerMargin: hMargin,
      footerMargin: fMargin,
      copies: copies,
    );
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize => 34;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(paperSize);
    out.writeShort(scale);
    out.writeShort(pageStart);
    out.writeShort(fitWidth);
    out.writeShort(fitHeight);
    out.writeShort(options);
    out.writeShort(hResolution);
    out.writeShort(vResolution);
    out.writeDouble(headerMargin);
    out.writeDouble(footerMargin);
    out.writeShort(copies);
  }
}

abstract class MarginRecordBase extends Record {
  double margin; // in inches

  MarginRecordBase(this.margin);

  @override
  int get dataSize => 8;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeDouble(margin);
  }
}

class LeftMarginRecord extends MarginRecordBase {
  static const int recordSid = 0x0026;
  LeftMarginRecord([super.margin = 0.7]);
  factory LeftMarginRecord.parse(RecordInputStream ris) {
    final m = ris.readDouble();
    if (ris.available > 0) ris.readRemainder();
    return LeftMarginRecord(m);
  }
  @override
  int get sid => recordSid;
}

class RightMarginRecord extends MarginRecordBase {
  static const int recordSid = 0x0027;
  RightMarginRecord([super.margin = 0.7]);
  factory RightMarginRecord.parse(RecordInputStream ris) {
    final m = ris.readDouble();
    if (ris.available > 0) ris.readRemainder();
    return RightMarginRecord(m);
  }
  @override
  int get sid => recordSid;
}

class TopMarginRecord extends MarginRecordBase {
  static const int recordSid = 0x0028;
  TopMarginRecord([super.margin = 0.75]);
  factory TopMarginRecord.parse(RecordInputStream ris) {
    final m = ris.readDouble();
    if (ris.available > 0) ris.readRemainder();
    return TopMarginRecord(m);
  }
  @override
  int get sid => recordSid;
}

class BottomMarginRecord extends MarginRecordBase {
  static const int recordSid = 0x0029;
  BottomMarginRecord([super.margin = 0.75]);
  factory BottomMarginRecord.parse(RecordInputStream ris) {
    final m = ris.readDouble();
    if (ris.available > 0) ris.readRemainder();
    return BottomMarginRecord(m);
  }
  @override
  int get sid => recordSid;
}

abstract class PageBreakRecordBase extends Record {
  final List<int> breaks; // row or column indexes (0-based)

  PageBreakRecordBase([List<int>? initial]) : breaks = initial ?? [];

  @override
  int get dataSize => 2 + 6 * breaks.length;

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(breaks.length);
    for (final b in breaks) {
      out.writeShort(b + 1);
      out.writeShort(0); // subFrom
      out.writeShort(sid == HorizontalPageBreakRecord.recordSid ? 255 : 65535); // subTo
    }
  }

  static List<int> parseBreaks(RecordInputStream ris) {
    final count = ris.readUShort();
    final list = <int>[];
    for (var i = 0; i < count; i++) {
      if (ris.available < 6) break;
      final main = ris.readUShort() - 1;
      ris.readUShort(); // subFrom
      ris.readUShort(); // subTo
      list.add(main);
    }
    if (ris.available > 0) ris.readRemainder();
    return list;
  }
}

class HorizontalPageBreakRecord extends PageBreakRecordBase {
  static const int recordSid = 0x001B;
  HorizontalPageBreakRecord([super.initial]);
  factory HorizontalPageBreakRecord.parse(RecordInputStream ris) =>
      HorizontalPageBreakRecord(PageBreakRecordBase.parseBreaks(ris));
  @override
  int get sid => recordSid;
}

class VerticalPageBreakRecord extends PageBreakRecordBase {
  static const int recordSid = 0x001A;
  VerticalPageBreakRecord([super.initial]);
  factory VerticalPageBreakRecord.parse(RecordInputStream ris) =>
      VerticalPageBreakRecord(PageBreakRecordBase.parseBreaks(ris));
  @override
  int get sid => recordSid;
}

// Port of org.apache.poi.hssf.record.RecordFactory
library;

import 'bof_record.dart';
import 'boundsheet_record.dart';
import 'cell_records.dart';
import 'cf_header_record.dart';
import 'cf_rule_record.dart';
import 'dimensions_record.dart';
import 'dv_record.dart';
import 'dval_record.dart';
import 'eof_record.dart';
import 'header_footer_records.dart';
import 'hyperlink_record.dart';
import 'page_layout_records.dart';
import 'protection_records.dart';
import 'record.dart';
import 'record_input_stream.dart';
import 'row_record.dart';
import 'sheet_records.dart';
import 'sst_record.dart';
import 'style_records.dart';
import 'unknown_record.dart';

class RecordFactory {
  RecordFactory._();

  /// Cria a instância do [Record] adequado para o [sid] lido no [ris].
  static Record createRecord(RecordInputStream ris) {
    final sid = ris.sid;
    switch (sid) {
      case BOFRecord.recordSid:
        return BOFRecord.parse(ris);
      case EOFRecord.recordSid:
        return EOFRecord.parse(ris);
      case BoundSheetRecord.recordSid:
        return BoundSheetRecord.parse(ris);
      case SSTRecord.recordSid:
        return SSTRecord.parse(ris);
      case LabelSSTRecord.recordSid:
        return LabelSSTRecord.parse(ris);
      case NumberRecord.recordSid:
        return NumberRecord.parse(ris);
      case BlankRecord.recordSid:
        return BlankRecord.parse(ris);
      case FormulaRecord.recordSid:
        return FormulaRecord.parse(ris);
      case RKRecord.recordSid:
        return RKRecord.parse(ris);
      case MulRKRecord.recordSid:
        return MulRKRecord.parse(ris);
      case MulBlankRecord.recordSid:
        return MulBlankRecord.parse(ris);
      case LabelRecord.recordSid:
        return LabelRecord.parse(ris);
      case BoolErrRecord.recordSid:
        return BoolErrRecord.parse(ris);
      case StringRecord.recordSid:
        return StringRecord.parse(ris);
      case MergeCellsRecord.recordSid:
        return MergeCellsRecord.parse(ris);
      case ColumnInfoRecord.recordSid:
        return ColumnInfoRecord.parse(ris);
      case DefaultColWidthRecord.recordSid:
        return DefaultColWidthRecord.parse(ris);
      case WindowTwoRecord.recordSid:
        return WindowTwoRecord.parse(ris);
      case PaneRecord.recordSid:
        return PaneRecord.parse(ris);
      case AutoFilterInfoRecord.recordSid:
        return AutoFilterInfoRecord.parse(ris);
      case HyperlinkRecord.recordSid:
        return HyperlinkRecord.parse(ris);
      case HeaderRecord.recordSid:
        return HeaderRecord.parse(ris);
      case FooterRecord.recordSid:
        return FooterRecord.parse(ris);
      case PrintSetupRecord.recordSid:
        return PrintSetupRecord.parse(ris);
      case LeftMarginRecord.recordSid:
        return LeftMarginRecord.parse(ris);
      case RightMarginRecord.recordSid:
        return RightMarginRecord.parse(ris);
      case TopMarginRecord.recordSid:
        return TopMarginRecord.parse(ris);
      case BottomMarginRecord.recordSid:
        return BottomMarginRecord.parse(ris);
      case HorizontalPageBreakRecord.recordSid:
        return HorizontalPageBreakRecord.parse(ris);
      case VerticalPageBreakRecord.recordSid:
        return VerticalPageBreakRecord.parse(ris);
      case ProtectRecord.recordSid:
        return ProtectRecord.parse(ris);
      case PasswordRecord.recordSid:
        return PasswordRecord.parse(ris);
      case CFHeaderRecord.recordSid:
        return CFHeaderRecord.parse(ris);
      case CFRuleRecord.recordSid:
        return CFRuleRecord.parse(ris);
      case DVALRecord.recordSid:
        return DVALRecord.parse(ris);
      case DVRecord.recordSid:
        return DVRecord.parse(ris);
      case RowRecord.recordSid:
        return RowRecord.parse(ris);
      case DimensionsRecord.recordSid:
        return DimensionsRecord.parse(ris);
      case HSSFFontRecord.recordSid:
        return HSSFFontRecord.parse(ris);
      case ExtendedFormatRecord.recordSid:
        return ExtendedFormatRecord.parse(ris);
      case FormatRecord.recordSid:
        return FormatRecord.parse(ris);
      case PaletteRecord.recordSid:
        return PaletteRecord.parse(ris);
      case StyleRecord.recordSid:
        return StyleRecord.parse(ris);
      default:
        return UnknownRecord(sid, ris.readRemainder());
    }
  }

  /// Lê a sequência completa de registros BIFF8 a partir do [ris].
  static List<Record> createRecords(RecordInputStream ris) {
    final records = <Record>[];
    while (ris.hasNextRecord()) {
      ris.nextRecord();
      // sid 0 nao e um record BIFF valido: e o padding de zeros que preenche o
      // documento ate o limite de setor. Encerra a leitura.
      if (ris.sid == 0) break;
      records.add(createRecord(ris));
    }
    return records;
  }
}

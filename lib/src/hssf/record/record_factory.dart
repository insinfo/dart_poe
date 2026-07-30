// Port of org.apache.poi.hssf.record.RecordFactory
library;

import 'bof_record.dart';
import 'boundsheet_record.dart';
import 'cell_records.dart';
import 'dimensions_record.dart';
import 'eof_record.dart';
import 'record.dart';
import 'record_input_stream.dart';
import 'row_record.dart';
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

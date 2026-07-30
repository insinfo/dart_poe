// Port of org.apache.poi.hssf.record.SSTRecord
library;

import '../../common/io/biff_string_util.dart';
import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

class SSTRecord extends Record {
  static const int recordSid = 0x00FC;

  int totalStrings;
  final List<String> _strings = [];

  SSTRecord([this.totalStrings = 0]);

  List<String> get strings => List.unmodifiable(_strings);
  int get uniqueStrings => _strings.length;

  int addString(String str) {
    totalStrings++;
    var idx = _strings.indexOf(str);
    if (idx < 0) {
      _strings.add(str);
      idx = _strings.length - 1;
    }
    return idx;
  }

  String getString(int index) => _strings[index];

  factory SSTRecord.parse(RecordInputStream ris) {
    final total = ris.readInt();
    final unique = ris.readInt();
    final record = SSTRecord(total);

    for (var i = 0; i < unique; i++) {
      if (ris.available < 3) break;
      final str = BiffStringUtil.readUnicodeString(ris);
      record._strings.add(str);
    }

    if (ris.available > 0) ris.readRemainder();
    return record;
  }

  @override
  int get sid => recordSid;

  @override
  int get dataSize {
    var size = 8;
    for (final str in _strings) {
      final is16Bit = str.codeUnits.any((c) => c > 0xFF);
      size += 2 + 1 + (is16Bit ? str.length * 2 : str.length);
    }
    return size;
  }

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeInt(totalStrings);
    out.writeInt(_strings.length);
    for (final str in _strings) {
      BiffStringUtil.writeUnicodeString(out, str);
    }
  }
}

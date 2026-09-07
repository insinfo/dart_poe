// Port of org.apache.poi.xssf.binary.XSSFBSharedStringsTable
library;

import 'dart:typed_data';
import '../../common/io/little_endian.dart';
import '../../common/io/little_endian_input.dart';
import 'xssfb_parser.dart';
import 'xssfb_record_type.dart';
import 'xssfb_utils.dart';

class XSSFBSharedStringsTable {
  int count = 0;
  int uniqueCount = 0;
  final List<String> _strings = [];

  List<String> get strings => List.unmodifiable(_strings);

  XSSFBSharedStringsTable();

  factory XSSFBSharedStringsTable.fromBytes(Uint8List bytes) {
    final sst = XSSFBSharedStringsTable();
    final reader = _SSTBinaryReader(LittleEndianByteArrayInputStream(bytes), sst);
    reader.parse();
    return sst;
  }

  String getItemAt(int index) {
    if (index >= 0 && index < _strings.length) {
      return _strings[index];
    }
    return '';
  }

  void addString(String str) {
    _strings.add(str);
    count++;
    uniqueCount = _strings.length;
  }
}

class _SSTBinaryReader extends XSSFBParser {
  final XSSFBSharedStringsTable sst;

  _SSTBinaryReader(super.input, this.sst);

  @override
  void handleRecord(int recordType, Uint8List data) {
    final type = XSSFBRecordType.lookup(recordType);
    switch (type) {
      case XSSFBRecordType.brtBeginSst:
        if (data.length >= 8) {
          sst.count = LittleEndian.getInt(data, 0);
          sst.uniqueCount = LittleEndian.getInt(data, 4);
        }
      case XSSFBRecordType.brtSstItem:
        if (data.isNotEmpty) {
          final sb = StringBuffer();
          XSSFBUtils.readXLWideString(data, 1, sb);
          sst._strings.add(sb.toString());
        }
      default:
        break;
    }
  }
}

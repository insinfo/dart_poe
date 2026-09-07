// Port of org.apache.poi.hssf.record.HeaderRecord and FooterRecord
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../common/io/little_endian_output.dart';
import 'record.dart';
import 'record_input_stream.dart';

abstract class HeaderFooterRecordBase extends Record {
  String text;

  HeaderFooterRecordBase([this.text = '']);

  bool get _is16Bit => text.codeUnits.any((c) => c > 0xFF);

  @override
  int get dataSize {
    if (text.isEmpty) return 0;
    return 3 + text.length * (_is16Bit ? 2 : 1);
  }

  @override
  void serializeValue(LittleEndianOutput out) {
    if (text.isEmpty) return;
    out.writeShort(text.length);
    final is16 = _is16Bit;
    out.writeByte(is16 ? 0x01 : 0x00);
    if (is16) {
      for (final c in text.codeUnits) {
        out.writeShort(c);
      }
    } else {
      out.write(latin1.encode(text));
    }
  }

  static String parseText(RecordInputStream ris) {
    if (ris.available == 0) return '';
    final len = ris.readShort();
    if (len == 0) return '';
    final is16 = ris.readByte() != 0;
    if (is16) {
      final chars = List<int>.generate(len, (_) => ris.readUShort());
      if (ris.available > 0) ris.readRemainder();
      return String.fromCharCodes(chars);
    } else {
      final bytes = Uint8List(len);
      ris.readFully(bytes);
      if (ris.available > 0) ris.readRemainder();
      return latin1.decode(bytes);
    }
  }
}

/// HEADER (0x0014): Cabeçalho de impressão da planilha em BIFF8.
class HeaderRecord extends HeaderFooterRecordBase {
  static const int recordSid = 0x0014;

  HeaderRecord([super.text = '']);

  factory HeaderRecord.parse(RecordInputStream ris) =>
      HeaderRecord(HeaderFooterRecordBase.parseText(ris));

  @override
  int get sid => recordSid;
}

/// FOOTER (0x0015): Rodapé de impressão da planilha em BIFF8.
class FooterRecord extends HeaderFooterRecordBase {
  static const int recordSid = 0x0015;

  FooterRecord([super.text = '']);

  factory FooterRecord.parse(RecordInputStream ris) =>
      FooterRecord(HeaderFooterRecordBase.parseText(ris));

  @override
  int get sid => recordSid;
}

// Port of org.apache.poi.hssf.record.HyperlinkRecord (sid 0x01B8)
library;

import 'dart:typed_data';

import '../../common/io/little_endian_output.dart';
import '../../hpsf/class_id.dart';
import '../../ss/util/cell_range_address.dart';
import 'record.dart';
import 'record_input_stream.dart';

class HyperlinkRecord extends Record {
  static const int recordSid = 0x01B8;

  static const int hlinkUrl = 0x01;
  static const int hlinkAbs = 0x02;
  static const int hlinkPlace = 0x08;
  static const int hlinkLabel = 0x14;
  static const int hlinkTargetFrame = 0x80;
  static const int hlinkUncPath = 0x100;

  static final Uint8List urlTail = Uint8List.fromList([
    0x79, 0x58, 0x81, 0xF4, 0x3B, 0x1D, 0x7F, 0x48,
    0xAF, 0x2C, 0x82, 0x5D, 0xC4, 0x85, 0x27, 0x63,
    0x00, 0x00, 0x00, 0x00, 0xA5, 0xAB, 0x00, 0x00,
  ]);

  static final Uint8List fileTail = Uint8List.fromList([
    0xFF, 0xFF, 0xAD, 0xDE, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  ]);

  CellRangeAddress range;
  ClassID guid;
  int linkOpts = 0;
  String? _label;
  String? _targetFrame;
  ClassID? moniker;
  int fileOpts = 0;
  String? _shortFilename;
  String? _address;
  String? _textMark;
  Uint8List? uninterpretedTail;

  HyperlinkRecord({
    CellRangeAddress? range,
    ClassID? guid,
  })  : range = range ?? CellRangeAddress(0, 0, 0, 0),
        guid = guid ?? ClassID.stdMoniker;

  factory HyperlinkRecord.parse(RecordInputStream inStream) {
    final firstRow = inStream.readUShort();
    final lastRow = inStream.readUShort();
    final firstCol = inStream.readUShort();
    final lastCol = inStream.readUShort();
    final range = CellRangeAddress(firstRow, lastRow, firstCol, lastCol);

    final guid = ClassID.read(inStream);
    final streamVersion = inStream.readInt();
    if (streamVersion != 2) {
      throw FormatException(
          'Stream version invalido em HyperlinkRecord: $streamVersion');
    }
    final linkOpts = inStream.readInt();

    String? label;
    if ((linkOpts & hlinkLabel) != 0) {
      final len = inStream.readInt();
      label = _readUnicodeLE(inStream, len);
    }

    String? targetFrame;
    if ((linkOpts & hlinkTargetFrame) != 0) {
      final len = inStream.readInt();
      targetFrame = _readUnicodeLE(inStream, len);
    }

    ClassID? moniker;
    String? address;
    String? shortFilename;
    var fileOpts = 0;
    Uint8List? tail;

    if ((linkOpts & hlinkUrl) != 0 && (linkOpts & hlinkUncPath) != 0) {
      final nChars = inStream.readInt();
      address = _readUnicodeLE(inStream, nChars);
    } else if ((linkOpts & hlinkUrl) != 0) {
      moniker = ClassID.read(inStream);
      if (moniker == ClassID.urlMoniker) {
        final length = inStream.readInt();
        final rem = inStream.available;
        if (length == rem) {
          final nChars = length ~/ 2;
          address = _readUnicodeLE(inStream, nChars);
        } else {
          final nChars = (length - 24) ~/ 2;
          address = _readUnicodeLE(inStream, nChars);
          tail = _readBytes(inStream, 24);
        }
      } else if (moniker == ClassID.fileMoniker) {
        fileOpts = inStream.readShort();
        final len = inStream.readInt();
        final buf = _readBytes(inStream, len);
        shortFilename = String.fromCharCodes(buf);
        tail = _readBytes(inStream, 24);
        final size = inStream.readInt();
        if (size > 0) {
          final charDataSize = inStream.readInt();
          inStream.readUShort(); // usKeyValue
          address = _readUnicodeLE(inStream, charDataSize ~/ 2);
        }
      }
    }

    String? textMark;
    if ((linkOpts & hlinkPlace) != 0) {
      final len = inStream.readInt();
      textMark = _readUnicodeLE(inStream, len);
    }

    final rec = HyperlinkRecord(range: range, guid: guid)
      ..linkOpts = linkOpts
      .._label = label != null ? _appendNullTerm(label) : null
      .._targetFrame = targetFrame != null ? _appendNullTerm(targetFrame) : null
      ..moniker = moniker
      ..fileOpts = fileOpts
      .._shortFilename = shortFilename != null ? _appendNullTerm(shortFilename) : null
      .._address = address != null ? _appendNullTerm(address) : null
      .._textMark = textMark != null ? _appendNullTerm(textMark) : null
      ..uninterpretedTail = tail;

    if (inStream.available > 0) {
      inStream.readRemainder();
    }
    return rec;
  }

  void newUrlLink() {
    range = CellRangeAddress(0, 0, 0, 0);
    guid = ClassID.stdMoniker;
    linkOpts = hlinkUrl | hlinkAbs | hlinkLabel;
    label = '';
    moniker = ClassID.urlMoniker;
    _address = '\u0000';
    uninterpretedTail = urlTail;
  }

  void newFileLink() {
    range = CellRangeAddress(0, 0, 0, 0);
    guid = ClassID.stdMoniker;
    linkOpts = hlinkUrl | hlinkLabel;
    fileOpts = 0;
    label = '';
    moniker = ClassID.fileMoniker;
    _address = null;
    _shortFilename = '\u0000';
    uninterpretedTail = fileTail;
  }

  void newDocumentLink() {
    range = CellRangeAddress(0, 0, 0, 0);
    guid = ClassID.stdMoniker;
    linkOpts = hlinkLabel | hlinkPlace;
    label = '';
    moniker = ClassID.fileMoniker;
    _address = '\u0000';
    _textMark = '\u0000';
  }

  String? get label => _label != null ? _cleanString(_label!) : null;
  set label(String? l) => _label = l != null ? _appendNullTerm(l) : null;

  String? get targetFrame =>
      _targetFrame != null ? _cleanString(_targetFrame!) : null;
  set targetFrame(String? tf) =>
      _targetFrame = tf != null ? _appendNullTerm(tf) : null;

  String? get shortFilename =>
      _shortFilename != null ? _cleanString(_shortFilename!) : null;
  set shortFilename(String? sf) =>
      _shortFilename = sf != null ? _appendNullTerm(sf) : null;

  String get address {
    if ((linkOpts & hlinkUrl) != 0 && moniker == ClassID.fileMoniker) {
      return _cleanString(_address ?? _shortFilename ?? '');
    } else if ((linkOpts & hlinkPlace) != 0) {
      return _cleanString(_textMark ?? '');
    } else {
      return _cleanString(_address ?? '');
    }
  }

  set address(String addr) {
    if ((linkOpts & hlinkUrl) != 0 && moniker == ClassID.fileMoniker) {
      _shortFilename = _appendNullTerm(addr);
    } else if ((linkOpts & hlinkPlace) != 0) {
      _textMark = _appendNullTerm(addr);
    } else {
      _address = _appendNullTerm(addr);
    }
  }

  String? get textMark => _textMark != null ? _cleanString(_textMark!) : null;
  set textMark(String? tm) =>
      _textMark = tm != null ? _appendNullTerm(tm) : null;

  bool get isUrlLink => (linkOpts & hlinkUrl) > 0 && (linkOpts & hlinkAbs) > 0;
  bool get isFileLink =>
      (linkOpts & hlinkUrl) > 0 && (linkOpts & hlinkAbs) == 0;
  bool get isDocumentLink => (linkOpts & hlinkPlace) > 0;

  @override
  int get sid => recordSid;

  @override
  int get dataSize {
    var size = 8; // rwFirst, rwLast, colFirst, colLast
    size += ClassID.length; // 16
    size += 4; // streamVersion
    size += 4; // linkOpts
    if ((linkOpts & hlinkLabel) != 0) {
      size += 4;
      size += (_label?.length ?? 0) * 2;
    }
    if ((linkOpts & hlinkTargetFrame) != 0) {
      size += 4;
      size += (_targetFrame?.length ?? 0) * 2;
    }
    if ((linkOpts & hlinkUrl) != 0 && (linkOpts & hlinkUncPath) != 0) {
      size += 4;
      size += (_address?.length ?? 0) * 2;
    }
    if ((linkOpts & hlinkUrl) != 0 && (linkOpts & hlinkUncPath) == 0) {
      size += ClassID.length;
      if (moniker == ClassID.urlMoniker) {
        size += 4;
        size += (_address?.length ?? 0) * 2;
        if (uninterpretedTail != null) {
          size += 24;
        }
      } else if (moniker == ClassID.fileMoniker) {
        size += 2; // fileOpts
        size += 4; // len
        size += (_shortFilename?.length ?? 0);
        size += 24; // tail
        size += 4; // size
        if (_address != null) {
          size += 6;
          size += _address!.length * 2;
        }
      }
    }
    if ((linkOpts & hlinkPlace) != 0) {
      size += 4;
      size += (_textMark?.length ?? 0) * 2;
    }
    return size;
  }

  @override
  void serializeValue(LittleEndianOutput out) {
    out.writeShort(range.firstRow);
    out.writeShort(range.lastRow);
    out.writeShort(range.firstCol);
    out.writeShort(range.lastCol);

    guid.write(out);
    out.writeInt(2); // streamVersion
    out.writeInt(linkOpts);

    if ((linkOpts & hlinkLabel) != 0) {
      final l = _label ?? '\u0000';
      out.writeInt(l.length);
      _writeUnicodeLE(out, l);
    }

    if ((linkOpts & hlinkTargetFrame) != 0) {
      final tf = _targetFrame ?? '\u0000';
      out.writeInt(tf.length);
      _writeUnicodeLE(out, tf);
    }

    if ((linkOpts & hlinkUrl) != 0 && (linkOpts & hlinkUncPath) != 0) {
      final a = _address ?? '\u0000';
      out.writeInt(a.length);
      _writeUnicodeLE(out, a);
    } else if ((linkOpts & hlinkUrl) != 0) {
      moniker?.write(out);
      if (moniker == ClassID.urlMoniker) {
        final a = _address ?? '\u0000';
        if (uninterpretedTail == null) {
          out.writeInt(a.length * 2);
          _writeUnicodeLE(out, a);
        } else {
          out.writeInt(a.length * 2 + 24);
          _writeUnicodeLE(out, a);
          out.write(uninterpretedTail!);
        }
      } else if (moniker == ClassID.fileMoniker) {
        out.writeShort(fileOpts);
        final sf = _shortFilename ?? '\u0000';
        out.writeInt(sf.length);
        out.write(Uint8List.fromList(sf.codeUnits));
        out.write(uninterpretedTail ?? fileTail);
        if (_address == null) {
          out.writeInt(0);
        } else {
          final addrBytes = _address!.length * 2;
          out.writeInt(addrBytes + 6);
          out.writeInt(addrBytes);
          out.writeShort(3);
          _writeUnicodeLE(out, _address!);
        }
      }
    }

    if ((linkOpts & hlinkPlace) != 0) {
      final tm = _textMark ?? '\u0000';
      out.writeInt(tm.length);
      _writeUnicodeLE(out, tm);
    }
  }

  static String _cleanString(String s) {
    final idx = s.indexOf('\u0000');
    if (idx < 0) return s;
    return s.substring(0, idx);
  }

  static String _appendNullTerm(String s) {
    if (s.endsWith('\u0000')) return s;
    return '$s\u0000';
  }

  static Uint8List _readBytes(RecordInputStream inStream, int len) {
    final buf = Uint8List(len);
    inStream.readFully(buf);
    return buf;
  }

  static String _readUnicodeLE(RecordInputStream input, int charCount) {
    final buf = Uint8List(charCount * 2);
    input.readFully(buf);
    final bd = ByteData.sublistView(buf);
    final chars = List<int>.generate(
        charCount, (i) => bd.getUint16(i * 2, Endian.little));
    return _cleanString(String.fromCharCodes(chars));
  }

  static void _writeUnicodeLE(LittleEndianOutput out, String str) {
    final buf = Uint8List(str.length * 2);
    final bd = ByteData.sublistView(buf);
    for (var i = 0; i < str.length; i++) {
      bd.setUint16(i * 2, str.codeUnitAt(i), Endian.little);
    }
    out.write(buf);
  }
}

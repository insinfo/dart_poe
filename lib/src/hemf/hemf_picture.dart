// Port of org.apache.poi.hemf.usermodel.HemfPicture and records
library;

import 'dart:typed_data';

import '../common/io/little_endian.dart';

/// Record types for Enhanced Metafile (EMF 32-bit, [MS-EMF]).
class HemfRecordType {
  HemfRecordType._();

  static const int header = 0x00000001;
  static const int polyPolygon = 0x00000008;
  static const int setWindowExtEx = 0x00000009;
  static const int setWindowOrgEx = 0x0000000A;
  static const int setViewportExtEx = 0x0000000B;
  static const int setViewportOrgEx = 0x0000000C;
  static const int eof = 0x0000000E;
  static const int setPixelV = 0x0000000F;
  static const int setMapMode = 0x00000011;
  static const int setBkMode = 0x00000012;
  static const int setPolyFillMode = 0x00000013;
  static const int setROP2 = 0x00000014;
  static const int setStretchBltMode = 0x00000015;
  static const int setTextAlign = 0x00000016;
  static const int setTextColor = 0x00000018;
  static const int setBkColor = 0x00000019;
  static const int lineTo = 0x00000036;
  static const int moveToEx = 0x0000001B;
  static const int saveDC = 0x00000021;
  static const int restoreDC = 0x00000022;
  static const int intersectClipRect = 0x0000001E;
  static const int ellipse = 0x0000002A;
  static const int rectangle = 0x0000002B;
  static const int roundRect = 0x0000002C;
  static const int arc = 0x0000002D;
  static const int chord = 0x0000002E;
  static const int pie = 0x0000002F;
  static const int selectPalette = 0x00000030;
  static const int createPalette = 0x00000031;
  static const int setPaletteEntries = 0x00000032;
  static const int resizePalette = 0x00000033;
  static const int selectObject = 0x00000025;
  static const int createPen = 0x00000026;
  static const int createBrushIndirect = 0x00000027;
  static const int deleteObject = 0x00000028;
  static const int angleArc = 0x00000029;
  static const int bitBlt = 0x0000004C;
  static const int stretchBlt = 0x0000004D;
  static const int stretchDIBits = 0x00000051;
  static const int extCreateFontIndirectW = 0x00000052;
  static const int extTextOutA = 0x00000053;
  static const int extTextOutW = 0x00000054;
  static const int polyBezier16 = 0x00000055;
  static const int polygon16 = 0x00000056;
  static const int polyline16 = 0x00000057;
  static const int polyBezierTo16 = 0x00000058;
  static const int polylineTo16 = 0x00000059;
  static const int polyPolyline16 = 0x0000005A;
  static const int polyPolygon16 = 0x0000005B;
  static const int comment = 0x00000046; // EMR_COMMENT (EMF+ container)

  static String getRecordName(int recordType) {
    switch (recordType) {
      case header: return 'Header';
      case eof: return 'EOF';
      case setWindowExtEx: return 'SetWindowExtEx';
      case setWindowOrgEx: return 'SetWindowOrgEx';
      case extTextOutW: return 'ExtTextOutW';
      case extTextOutA: return 'ExtTextOutA';
      case comment: return 'Comment';
      case rectangle: return 'Rectangle';
      case ellipse: return 'Ellipse';
      case lineTo: return 'LineTo';
      case moveToEx: return 'MoveToEx';
      case bitBlt: return 'BitBlt';
      case stretchDIBits: return 'StretchDIBits';
      default: return 'EmfRecord_0x${recordType.toRadixString(16)}';
    }
  }
}

/// Header of an Enhanced Metafile (EMF).
class HemfHeader {
  static const int signatureMagic = 0x28434D45; // ' EMF' in LE

  final int rclBoundsLeft;
  final int rclBoundsTop;
  final int rclBoundsRight;
  final int rclBoundsBottom;

  final int rclFrameLeft;
  final int rclFrameTop;
  final int rclFrameRight;
  final int rclFrameBottom;

  final int signature;
  final int version;
  final int bytes;
  final int records;
  final int handles;

  HemfHeader({
    required this.rclBoundsLeft,
    required this.rclBoundsTop,
    required this.rclBoundsRight,
    required this.rclBoundsBottom,
    required this.rclFrameLeft,
    required this.rclFrameTop,
    required this.rclFrameRight,
    required this.rclFrameBottom,
    required this.signature,
    required this.version,
    required this.bytes,
    required this.records,
    required this.handles,
  });

  factory HemfHeader.readFrom(Uint8List data, int offset) {
    if (offset + 48 > data.length) {
      throw FormatException('Unexpected EOF reading EMF header');
    }

    final bLeft = LittleEndian.getInt(data, offset);
    final bTop = LittleEndian.getInt(data, offset + 4);
    final bRight = LittleEndian.getInt(data, offset + 8);
    final bBottom = LittleEndian.getInt(data, offset + 12);

    final fLeft = LittleEndian.getInt(data, offset + 16);
    final fTop = LittleEndian.getInt(data, offset + 20);
    final fRight = LittleEndian.getInt(data, offset + 24);
    final fBottom = LittleEndian.getInt(data, offset + 28);

    final sig = LittleEndian.getInt(data, offset + 32);
    final ver = LittleEndian.getInt(data, offset + 36);
    final bytesLen = LittleEndian.getInt(data, offset + 40);
    final recCount = LittleEndian.getInt(data, offset + 44);
    final handles = offset + 48 <= data.length ? LittleEndian.getUShort(data, offset + 48) : 0;

    return HemfHeader(
      rclBoundsLeft: bLeft,
      rclBoundsTop: bTop,
      rclBoundsRight: bRight,
      rclBoundsBottom: bBottom,
      rclFrameLeft: fLeft,
      rclFrameTop: fTop,
      rclFrameRight: fRight,
      rclFrameBottom: fBottom,
      signature: sig,
      version: ver,
      bytes: bytesLen,
      records: recCount,
      handles: handles,
    );
  }

  int get boundsWidth => (rclBoundsRight - rclBoundsLeft).abs();
  int get boundsHeight => (rclBoundsBottom - rclBoundsTop).abs();
}

/// An individual 32-bit EMF record.
class HemfRecord {
  final int recordType;
  final int recordSize;
  final Uint8List data;

  HemfRecord({
    required this.recordType,
    required this.recordSize,
    required this.data,
  });

  String get recordName => HemfRecordType.getRecordName(recordType);

  /// Extracts text from ExtTextOutW or ExtTextOutA records.
  String? get text {
    if (recordType == HemfRecordType.extTextOutW && data.length >= 36) {
      // Offset 28: string length in characters, offset 32: string offset from record start
      final charsLen = LittleEndian.getInt(data, 20);
      final offString = LittleEndian.getInt(data, 24);
      final relOffset = offString - 8; // data starts at record offset 8
      if (relOffset >= 0 && relOffset + charsLen * 2 <= data.length) {
        final chars = <int>[];
        for (var i = 0; i < charsLen * 2; i += 2) {
          chars.add(data[relOffset + i] | (data[relOffset + i + 1] << 8));
        }
        return String.fromCharCodes(chars);
      }
    }
    return null;
  }

  @override
  String toString() => '$recordName(size: $recordSize)';
}

/// Pure Dart reader for Enhanced Metafile (EMF 32-bit) vector pictures.
class HemfPicture {
  final HemfHeader header;
  final List<HemfRecord> records;

  HemfPicture._({
    required this.header,
    required this.records,
  });

  /// Opens and parses an EMF vector picture from bytes.
  factory HemfPicture.fromBytes(Uint8List bytes) {
    if (bytes.length < 48) {
      throw FormatException('File too small to be an EMF picture');
    }

    var offset = 0;
    final recType = LittleEndian.getInt(bytes, offset);
    final recSize = LittleEndian.getInt(bytes, offset + 4);

    if (recType != HemfRecordType.header) {
      throw FormatException('EMF does not begin with EMR_HEADER record');
    }

    final header = HemfHeader.readFrom(bytes, offset + 8);
    if (header.signature != HemfHeader.signatureMagic) {
      throw FormatException(
        'Invalid EMF signature: expected 0x${HemfHeader.signatureMagic.toRadixString(16)}, got 0x${header.signature.toRadixString(16)}',
      );
    }

    offset += recSize;

    final records = <HemfRecord>[];

    while (offset + 8 <= bytes.length) {
      final type = LittleEndian.getInt(bytes, offset);
      final size = LittleEndian.getInt(bytes, offset + 4);

      if (size < 8 || offset + size > bytes.length) break;

      final dataBytes = Uint8List.fromList(bytes.sublist(offset + 8, offset + size));
      records.add(HemfRecord(
        recordType: type,
        recordSize: size,
        data: dataBytes,
      ));

      offset += size;

      if (type == HemfRecordType.eof) {
        break;
      }
    }

    return HemfPicture._(
      header: header,
      records: records,
    );
  }

  /// Extracts text found in ExtTextOut records.
  List<String> extractText() {
    final list = <String>[];
    for (final r in records) {
      final t = r.text;
      if (t != null && t.trim().isNotEmpty) {
        list.add(t.trim());
      }
    }
    return list;
  }

  int get recordCount => records.length;
}

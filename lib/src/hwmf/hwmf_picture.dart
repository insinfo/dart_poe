// Port of org.apache.poi.hwmf.usermodel.HwmfPicture and records
library;

import 'dart:convert';
import 'dart:typed_data';

import '../common/io/little_endian.dart';

/// Constants for WMF record types ([MS-WMF]).
class HwmfRecordType {
  HwmfRecordType._();

  static const int eof = 0x0000;
  static const int setBkColor = 0x0201;
  static const int setBkMode = 0x0102;
  static const int setMapMode = 0x0103;
  static const int setROP2 = 0x0104;
  static const int setPolyFillMode = 0x0106;
  static const int setStretchBltMode = 0x0107;
  static const int setTextCharExtra = 0x0108;
  static const int setTextColor = 0x0209;
  static const int setTextJustification = 0x020A;
  static const int setWindowOrg = 0x020B;
  static const int setWindowExt = 0x020C;
  static const int setViewportOrg = 0x020D;
  static const int setViewportExt = 0x020E;
  static const int offsetWindowOrg = 0x020F;
  static const int lineTo = 0x0213;
  static const int moveTo = 0x0214;
  static const int excludeClipRect = 0x0415;
  static const int intersectClipRect = 0x0416;
  static const int arc = 0x0817;
  static const int ellipse = 0x0418;
  static const int floodFill = 0x0419;
  static const int pie = 0x081A;
  static const int rectangle = 0x041B;
  static const int roundRect = 0x061C;
  static const int patBlt = 0x061D;
  static const int saveDC = 0x001E;
  static const int setPixel = 0x041F;
  static const int offsetClipRgn = 0x0220;
  static const int textOut = 0x0521;
  static const int bitBlt = 0x0922;
  static const int stretchBlt = 0x0B23;
  static const int polygon = 0x0324;
  static const int polyline = 0x0325;
  static const int escape = 0x0626;
  static const int restoreDC = 0x0127;
  static const int fillRgn = 0x0428;
  static const int extTextOut = 0x0A32;
  static const int polyPolygon = 0x0538;
  static const int createPalette = 0x00F7;
  static const int createBrushIndirect = 0x02FC;
  static const int createFontIndirect = 0x02FB;
  static const int createPenIndirect = 0x02FA;
  static const int deleteObject = 0x01F0;
  static const int selectObject = 0x012D;
  static const int dibBitBlt = 0x0940;
  static const int dibStretchBlt = 0x0B41;
  static const int stretchDIBits = 0x0F43;

  static String getRecordName(int recordType) {
    switch (recordType) {
      case eof: return 'EOF';
      case setWindowOrg: return 'SetWindowOrg';
      case setWindowExt: return 'SetWindowExt';
      case textOut: return 'TextOut';
      case extTextOut: return 'ExtTextOut';
      case polygon: return 'Polygon';
      case polyline: return 'Polyline';
      case rectangle: return 'Rectangle';
      case ellipse: return 'Ellipse';
      case bitBlt: return 'BitBlt';
      case dibBitBlt: return 'DibBitBlt';
      case stretchDIBits: return 'StretchDIBits';
      default: return 'WmfRecord_0x${recordType.toRadixString(16)}';
    }
  }
}

/// Optional 22-byte Placeable Header preceding a WMF file.
class HwmfPlaceableHeader {
  static const int magic = 0x9AC6CDD7;

  final int x1;
  final int y1;
  final int x2;
  final int y2;
  final int inch;

  HwmfPlaceableHeader({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.inch,
  });

  static HwmfPlaceableHeader? readFrom(Uint8List bytes) {
    if (bytes.length < 22) return null;
    final sig = LittleEndian.getUInt(bytes, 0);
    if (sig != magic) return null;

    final x1 = LittleEndian.getShort(bytes, 6);
    final y1 = LittleEndian.getShort(bytes, 8);
    final x2 = LittleEndian.getShort(bytes, 10);
    final y2 = LittleEndian.getShort(bytes, 12);
    final inch = LittleEndian.getUShort(bytes, 14);

    return HwmfPlaceableHeader(
      x1: x1,
      y1: y1,
      x2: x2,
      y2: y2,
      inch: inch,
    );
  }

  int get width => (x2 - x1).abs();
  int get height => (y2 - y1).abs();
}

/// Standard 18-byte WMF Header.
class HwmfHeader {
  final int fileType;
  final int headerSize;
  final int version;
  final int fileSize;
  final int numOfObjects;
  final int maxRecord;

  HwmfHeader({
    required this.fileType,
    required this.headerSize,
    required this.version,
    required this.fileSize,
    required this.numOfObjects,
    required this.maxRecord,
  });

  factory HwmfHeader.readFrom(Uint8List bytes, int offset) {
    if (offset + 18 > bytes.length) {
      throw FormatException('Unexpected EOF reading WMF header');
    }
    final fileType = LittleEndian.getUShort(bytes, offset);
    final headerSize = LittleEndian.getUShort(bytes, offset + 2);
    final version = LittleEndian.getUShort(bytes, offset + 4);
    final fileSize = LittleEndian.getInt(bytes, offset + 6);
    final numOfObjects = LittleEndian.getUShort(bytes, offset + 10);
    final maxRecord = LittleEndian.getInt(bytes, offset + 12);

    return HwmfHeader(
      fileType: fileType,
      headerSize: headerSize,
      version: version,
      fileSize: fileSize,
      numOfObjects: numOfObjects,
      maxRecord: maxRecord,
    );
  }
}

/// An individual WMF drawing or control record.
class HwmfRecord {
  final int recordType;
  final int recordSize; // In bytes
  final Uint8List parameters;

  HwmfRecord({
    required this.recordType,
    required this.recordSize,
    required this.parameters,
  });

  String get recordName => HwmfRecordType.getRecordName(recordType);

  /// Extracts text if this is a TextOut or ExtTextOut record.
  String? get text {
    if (recordType == HwmfRecordType.textOut && parameters.length >= 6) {
      final strLen = LittleEndian.getShort(parameters, 0);
      if (strLen > 0 && 2 + strLen <= parameters.length) {
        return latin1.decode(parameters.sublist(2, 2 + strLen));
      }
    } else if (recordType == HwmfRecordType.extTextOut && parameters.length >= 8) {
      final strLen = LittleEndian.getShort(parameters, 4);
      // string follows coordinates and flags
      if (strLen > 0 && 8 + strLen <= parameters.length) {
        return latin1.decode(parameters.sublist(8, 8 + strLen));
      }
    }
    return null;
  }

  @override
  String toString() => '$recordName(size: $recordSize)';
}

/// Pure Dart reader for Windows Metafile (WMF 16-bit) vector pictures.
class HwmfPicture {
  final HwmfPlaceableHeader? placeableHeader;
  final HwmfHeader header;
  final List<HwmfRecord> records;

  HwmfPicture._({
    this.placeableHeader,
    required this.header,
    required this.records,
  });

  /// Opens and parses a WMF vector picture from bytes.
  factory HwmfPicture.fromBytes(Uint8List bytes) {
    var offset = 0;
    final placeable = HwmfPlaceableHeader.readFrom(bytes);
    if (placeable != null) {
      offset = 22;
    }

    final header = HwmfHeader.readFrom(bytes, offset);
    offset += 18;

    final records = <HwmfRecord>[];

    while (offset + 6 <= bytes.length) {
      // Record size in 16-bit words
      final sizeInWords = LittleEndian.getUInt(bytes, offset);
      final sizeInBytes = sizeInWords * 2;
      final recordFunc = LittleEndian.getUShort(bytes, offset + 4);

      if (sizeInBytes < 6) break; // Invalid record size

      final paramLen = (sizeInBytes - 6 < (bytes.length - (offset + 6)))
          ? (sizeInBytes - 6)
          : (bytes.length - (offset + 6));
      final paramBytes = paramLen > 0
          ? Uint8List.fromList(bytes.sublist(offset + 6, offset + 6 + paramLen))
          : Uint8List(0);

      records.add(HwmfRecord(
        recordType: recordFunc,
        recordSize: sizeInBytes,
        parameters: paramBytes,
      ));

      offset += sizeInBytes;

      if (recordFunc == HwmfRecordType.eof) {
        break;
      }
    }

    return HwmfPicture._(
      placeableHeader: placeable,
      header: header,
      records: records,
    );
  }

  /// Extracts all text elements found in TextOut and ExtTextOut records.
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

  /// Total number of records.
  int get recordCount => records.length;
}

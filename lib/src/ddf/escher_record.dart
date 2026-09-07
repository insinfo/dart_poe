// Port of org.apache.poi.ddf.EscherRecord and records
library;

import 'dart:typed_data';

import '../common/io/little_endian.dart';
import 'escher_property.dart';
import 'escher_record_types.dart';

/// Base abstract class for all Escher Drawing records ([MS-ODRAW]).
class EscherRecord {
  final int options;
  final int recordId;
  final int recordSize;

  EscherRecord({
    required this.options,
    required this.recordId,
    required this.recordSize,
  });

  int get version => options & 0x000F;
  int get instance => (options >> 4) & 0x0FFF;
  bool get isContainer => version == 0x000F;
  String get recordName => EscherRecordTypes.getRecordName(recordId);

  /// Reads an Escher record header and its payload from [bytes] at [offset].
  /// Returns a record with `(record, nextOffset)`.
  static ({EscherRecord record, int nextOffset}) readFrom(Uint8List bytes, int offset) {
    if (offset + 8 > bytes.length) {
      throw FormatException('Unexpected EOF reading Escher record header');
    }

    final options = LittleEndian.getUShort(bytes, offset);
    final recordId = LittleEndian.getUShort(bytes, offset + 2);
    final recordSize = LittleEndian.getInt(bytes, offset + 4);
    final payloadOffset = offset + 8;

    final nextOffset = (payloadOffset + recordSize <= bytes.length)
        ? payloadOffset + recordSize
        : bytes.length;

    final version = options & 0x000F;
    final isContainer = version == 0x000F;

    if (isContainer) {
      final children = <EscherRecord>[];
      var childCur = payloadOffset;
      final childEnd = nextOffset;
      while (childCur + 8 <= childEnd) {
        final childRes = EscherRecord.readFrom(bytes, childCur);
        children.add(childRes.record);
        childCur = childRes.nextOffset;
      }
      return (
        record: EscherContainerRecord(
          options: options,
          recordId: recordId,
          recordSize: recordSize,
          childRecords: children,
        ),
        nextOffset: nextOffset,
      );
    }

    // Specific atom records
    switch (recordId) {
      case EscherRecordTypes.dgg:
        return (
          record: EscherDggRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.dg:
        return (
          record: EscherDgRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.spgr:
        return (
          record: EscherSpgrRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.sp:
        return (
          record: EscherSpRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.opt:
      case EscherRecordTypes.tertiaryOpt:
        return (
          record: EscherOptRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.clientAnchor:
        return (
          record: EscherClientAnchorRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.textbox:
      case EscherRecordTypes.clientTextbox:
        return (
          record: EscherTextboxRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      case EscherRecordTypes.bse:
        return (
          record: EscherBSERecord.parse(options, recordId, recordSize, bytes, payloadOffset),
          nextOffset: nextOffset,
        );
      default:
        // Check if BLIP record
        if (recordId >= EscherRecordTypes.blipEmf && recordId <= EscherRecordTypes.blipTiff) {
          return (
            record: EscherBlipRecord.parse(options, recordId, recordSize, bytes, payloadOffset),
            nextOffset: nextOffset,
          );
        }
        final rawData = bytes.sublist(payloadOffset, nextOffset);
        return (
          record: EscherUnknownRecord(
            options: options,
            recordId: recordId,
            recordSize: recordSize,
            data: rawData,
          ),
          nextOffset: nextOffset,
        );
    }
  }

  /// Serializes the record header and body to bytes.
  Uint8List toBytes() {
    final body = serializePayload();
    final builder = BytesBuilder();
    final hdr = ByteData(8);
    hdr.setUint16(0, options, Endian.little);
    hdr.setUint16(2, recordId, Endian.little);
    hdr.setUint32(4, body.length, Endian.little);
    builder.add(hdr.buffer.asUint8List());
    builder.add(body);
    return builder.toBytes();
  }

  Uint8List serializePayload() => Uint8List(0);

  @override
  String toString() => '$recordName(id: 0x${recordId.toRadixString(16)}, size: $recordSize)';
}

/// Container record containing child Escher records.
class EscherContainerRecord extends EscherRecord {
  final List<EscherRecord> childRecords;

  EscherContainerRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.childRecords,
  });

  /// Factory to construct a container with children.
  factory EscherContainerRecord.create(int recordId, List<EscherRecord> children) {
    var size = 0;
    for (final c in children) {
      size += 8 + c.recordSize;
    }
    return EscherContainerRecord(
      options: 0x000F, // Version 0x0F indicates container
      recordId: recordId,
      recordSize: size,
      childRecords: children,
    );
  }

  T? getChild<T extends EscherRecord>() {
    for (final child in childRecords) {
      if (child is T) return child;
    }
    return null;
  }

  EscherRecord? getChildById(int id) {
    for (final child in childRecords) {
      if (child.recordId == id) return child;
    }
    return null;
  }

  @override
  Uint8List serializePayload() {
    final builder = BytesBuilder();
    for (final child in childRecords) {
      builder.add(child.toBytes());
    }
    return builder.toBytes();
  }

  @override
  String toString() => '$recordName(children: ${childRecords.length})';
}

/// Drawing Group record containing document-wide drawing metadata.
class EscherDggRecord extends EscherRecord {
  final int maxShapeId;
  final int numClusters;
  final int numShapesSaved;
  final int drawingsSaved;

  EscherDggRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.maxShapeId,
    required this.numClusters,
    required this.numShapesSaved,
    required this.drawingsSaved,
  });

  factory EscherDggRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final maxShapeId = offset + 4 <= bytes.length ? LittleEndian.getInt(bytes, offset) : 0;
    final numClusters = offset + 8 <= bytes.length ? LittleEndian.getInt(bytes, offset + 4) : 0;
    final numShapesSaved = offset + 12 <= bytes.length ? LittleEndian.getInt(bytes, offset + 8) : 0;
    final drawingsSaved = offset + 16 <= bytes.length ? LittleEndian.getInt(bytes, offset + 12) : 0;
    return EscherDggRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      maxShapeId: maxShapeId,
      numClusters: numClusters,
      numShapesSaved: numShapesSaved,
      drawingsSaved: drawingsSaved,
    );
  }

  @override
  Uint8List serializePayload() {
    final buf = ByteData(16);
    buf.setInt32(0, maxShapeId, Endian.little);
    buf.setInt32(4, numClusters, Endian.little);
    buf.setInt32(8, numShapesSaved, Endian.little);
    buf.setInt32(12, drawingsSaved, Endian.little);
    return buf.buffer.asUint8List();
  }
}

/// Drawing record containing metadata for an individual drawing (sheet or slide).
class EscherDgRecord extends EscherRecord {
  final int numShapes;
  final int lastShapeId;

  EscherDgRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.numShapes,
    required this.lastShapeId,
  });

  factory EscherDgRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final numShapes = offset + 4 <= bytes.length ? LittleEndian.getInt(bytes, offset) : 0;
    final lastShapeId = offset + 8 <= bytes.length ? LittleEndian.getInt(bytes, offset + 4) : 0;
    return EscherDgRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      numShapes: numShapes,
      lastShapeId: lastShapeId,
    );
  }

  @override
  Uint8List serializePayload() {
    final buf = ByteData(8);
    buf.setInt32(0, numShapes, Endian.little);
    buf.setInt32(4, lastShapeId, Endian.little);
    return buf.buffer.asUint8List();
  }
}

/// Shape Group record defining the bounding coordinate rectangle for a group of shapes.
class EscherSpgrRecord extends EscherRecord {
  final int rectX1;
  final int rectY1;
  final int rectX2;
  final int rectY2;

  EscherSpgrRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.rectX1,
    required this.rectY1,
    required this.rectX2,
    required this.rectY2,
  });

  factory EscherSpgrRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final x1 = offset + 4 <= bytes.length ? LittleEndian.getInt(bytes, offset) : 0;
    final y1 = offset + 8 <= bytes.length ? LittleEndian.getInt(bytes, offset + 4) : 0;
    final x2 = offset + 12 <= bytes.length ? LittleEndian.getInt(bytes, offset + 8) : 0;
    final y2 = offset + 16 <= bytes.length ? LittleEndian.getInt(bytes, offset + 12) : 0;
    return EscherSpgrRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      rectX1: x1,
      rectY1: y1,
      rectX2: x2,
      rectY2: y2,
    );
  }

  @override
  Uint8List serializePayload() {
    final buf = ByteData(16);
    buf.setInt32(0, rectX1, Endian.little);
    buf.setInt32(4, rectY1, Endian.little);
    buf.setInt32(8, rectX2, Endian.little);
    buf.setInt32(12, rectY2, Endian.little);
    return buf.buffer.asUint8List();
  }
}

/// Shape record defining an individual shape ID and flags.
class EscherSpRecord extends EscherRecord {
  final int shapeId;
  final int flags;

  EscherSpRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.shapeId,
    required this.flags,
  });

  int get shapeType => instance;

  factory EscherSpRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final shapeId = offset + 4 <= bytes.length ? LittleEndian.getInt(bytes, offset) : 0;
    final flags = offset + 8 <= bytes.length ? LittleEndian.getInt(bytes, offset + 4) : 0;
    return EscherSpRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      shapeId: shapeId,
      flags: flags,
    );
  }

  @override
  Uint8List serializePayload() {
    final buf = ByteData(8);
    buf.setInt32(0, shapeId, Endian.little);
    buf.setInt32(4, flags, Endian.little);
    return buf.buffer.asUint8List();
  }
}

/// Options record containing shape formatting properties (lines, fills, geometry, etc.).
class EscherOptRecord extends EscherRecord {
  final List<EscherProperty> properties;

  EscherOptRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.properties,
  });

  factory EscherOptRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final numProperties = (options >> 4) & 0x0FFF;
    final props = <EscherProperty>[];

    var cur = offset;
    final complexDataOffsets = <({int propIndex, int length})>[];

    for (var i = 0; i < numProperties && cur + 6 <= bytes.length; i++) {
      final propId = LittleEndian.getUShort(bytes, cur);
      final propVal = LittleEndian.getInt(bytes, cur + 2);
      cur += 6;

      final isComplex = (propId & 0x8000) != 0;
      final isBlipId = (propId & 0x4000) != 0;

      if (isComplex) {
        complexDataOffsets.add((propIndex: props.length, length: propVal));
      }

      props.add(EscherProperty(
        id: propId,
        isComplex: isComplex,
        isBlipId: isBlipId,
        propertyValue: propVal,
      ));
    }

    // Read complex data payloads
    for (final cd in complexDataOffsets) {
      if (cur + cd.length <= bytes.length) {
        final cBytes = Uint8List.fromList(bytes.sublist(cur, cur + cd.length));
        cur += cd.length;
        final p = props[cd.propIndex];
        props[cd.propIndex] = EscherProperty(
          id: p.id,
          isComplex: p.isComplex,
          isBlipId: p.isBlipId,
          propertyValue: p.propertyValue,
          complexData: cBytes,
        );
      }
    }

    return EscherOptRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      properties: props,
    );
  }

  EscherProperty? getProperty(int id) {
    for (final p in properties) {
      if (p.propertyNumber == id || p.id == id) return p;
    }
    return null;
  }
}

/// Client anchor record specifying row/col coordinates in spreadsheets or positions.
class EscherClientAnchorRecord extends EscherRecord {
  final int flag;
  final int col1;
  final int dx1;
  final int row1;
  final int dy1;
  final int col2;
  final int dx2;
  final int row2;
  final int dy2;

  EscherClientAnchorRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.flag,
    required this.col1,
    required this.dx1,
    required this.row1,
    required this.dy1,
    required this.col2,
    required this.dx2,
    required this.row2,
    required this.dy2,
  });

  factory EscherClientAnchorRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    if (offset + 18 <= bytes.length) {
      final flag = LittleEndian.getUShort(bytes, offset);
      final col1 = LittleEndian.getUShort(bytes, offset + 2);
      final dx1 = LittleEndian.getUShort(bytes, offset + 4);
      final row1 = LittleEndian.getUShort(bytes, offset + 6);
      final dy1 = LittleEndian.getUShort(bytes, offset + 8);
      final col2 = LittleEndian.getUShort(bytes, offset + 10);
      final dx2 = LittleEndian.getUShort(bytes, offset + 12);
      final row2 = LittleEndian.getUShort(bytes, offset + 14);
      final dy2 = LittleEndian.getUShort(bytes, offset + 16);
      return EscherClientAnchorRecord(
        options: options,
        recordId: recordId,
        recordSize: recordSize,
        flag: flag,
        col1: col1,
        dx1: dx1,
        row1: row1,
        dy1: dy1,
        col2: col2,
        dx2: dx2,
        row2: row2,
        dy2: dy2,
      );
    }
    return EscherClientAnchorRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      flag: 0, col1: 0, dx1: 0, row1: 0, dy1: 0, col2: 0, dx2: 0, row2: 0, dy2: 0,
    );
  }

  @override
  Uint8List serializePayload() {
    final buf = ByteData(18);
    buf.setUint16(0, flag, Endian.little);
    buf.setUint16(2, col1, Endian.little);
    buf.setUint16(4, dx1, Endian.little);
    buf.setUint16(6, row1, Endian.little);
    buf.setUint16(8, dy1, Endian.little);
    buf.setUint16(10, col2, Endian.little);
    buf.setUint16(12, dx2, Endian.little);
    buf.setUint16(14, row2, Endian.little);
    buf.setUint16(16, dy2, Endian.little);
    return buf.buffer.asUint8List();
  }
}

/// Textbox record containing text bytes in legacy drawing shapes.
class EscherTextboxRecord extends EscherRecord {
  final Uint8List data;

  EscherTextboxRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.data,
  });

  factory EscherTextboxRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final data = (offset + recordSize <= bytes.length)
        ? bytes.sublist(offset, offset + recordSize)
        : bytes.sublist(offset);
    return EscherTextboxRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      data: Uint8List.fromList(data),
    );
  }

  @override
  Uint8List serializePayload() => data;
}

/// Blip Store Entry record describing an image in the drawing.
class EscherBSERecord extends EscherRecord {
  final int blipTypeWin32;
  final int blipTypeMacOS;
  final Uint8List uid;
  final int tag;
  final int blipSize;
  final int refCount;
  final int blipOffset;
  final EscherBlipRecord? blipRecord;

  EscherBSERecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.blipTypeWin32,
    required this.blipTypeMacOS,
    required this.uid,
    required this.tag,
    required this.blipSize,
    required this.refCount,
    required this.blipOffset,
    this.blipRecord,
  });

  factory EscherBSERecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    final btWin32 = offset < bytes.length ? bytes[offset] : 0;
    final btMacOS = offset + 1 < bytes.length ? bytes[offset + 1] : 0;
    final uid = (offset + 18 <= bytes.length)
        ? Uint8List.fromList(bytes.sublist(offset + 2, offset + 18))
        : Uint8List(16);
    final tag = offset + 20 <= bytes.length ? LittleEndian.getUShort(bytes, offset + 18) : 0;
    final blipSize = offset + 24 <= bytes.length ? LittleEndian.getInt(bytes, offset + 20) : 0;
    final refCount = offset + 28 <= bytes.length ? LittleEndian.getInt(bytes, offset + 24) : 0;
    final blipOffset = offset + 32 <= bytes.length ? LittleEndian.getInt(bytes, offset + 28) : 0;

    EscherBlipRecord? blip;
    if (offset + 36 + 8 <= bytes.length) {
      try {
        final blipRes = EscherRecord.readFrom(bytes, offset + 36);
        if (blipRes.record is EscherBlipRecord) {
          blip = blipRes.record as EscherBlipRecord;
        }
      } catch (_) {}
    }

    return EscherBSERecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      blipTypeWin32: btWin32,
      blipTypeMacOS: btMacOS,
      uid: uid,
      tag: tag,
      blipSize: blipSize,
      refCount: refCount,
      blipOffset: blipOffset,
      blipRecord: blip,
    );
  }
}

/// BLIP record containing binary image bytes (PNG, JPEG, etc.).
class EscherBlipRecord extends EscherRecord {
  final Uint8List pictureData;

  EscherBlipRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.pictureData,
  });

  factory EscherBlipRecord.parse(int options, int recordId, int recordSize, Uint8List bytes, int offset) {
    // Blip header typically has 16 or 32 bytes UID
    var picOffset = offset + 17; // 16 bytes UID + 1 byte tag
    if (picOffset > bytes.length) picOffset = offset;
    final picEnd = (offset + recordSize <= bytes.length) ? offset + recordSize : bytes.length;
    final pData = picOffset < picEnd
        ? Uint8List.fromList(bytes.sublist(picOffset, picEnd))
        : Uint8List.fromList(bytes.sublist(offset, picEnd));

    return EscherBlipRecord(
      options: options,
      recordId: recordId,
      recordSize: recordSize,
      pictureData: pData,
    );
  }

  @override
  Uint8List serializePayload() => pictureData;
}

/// Generic unknown Escher record fallback.
class EscherUnknownRecord extends EscherRecord {
  final Uint8List data;

  EscherUnknownRecord({
    required super.options,
    required super.recordId,
    required super.recordSize,
    required this.data,
  });

  @override
  Uint8List serializePayload() => data;
}

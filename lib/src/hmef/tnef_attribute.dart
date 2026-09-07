// Port of org.apache.poi.hmef.attribute.TNEFAttribute and MAPIAttribute
library;

import 'dart:convert';
import 'dart:typed_data';

import '../common/io/little_endian.dart';
import 'tnef_property.dart';

/// Base class for all TNEF attributes.
class TNEFAttribute {
  final TNEFProperty property;
  final int type;
  final Uint8List data;
  final int checksum;

  TNEFAttribute({
    required this.property,
    required this.type,
    required this.data,
    required this.checksum,
  });

  /// Factory to parse an attribute from raw bytes at [offset].
  /// Returns a record with `(attribute, nextOffset)`.
  static ({TNEFAttribute attribute, int nextOffset}) readFrom(Uint8List bytes, int offset) {
    if (offset + 8 > bytes.length) {
      throw FormatException('Unexpected EOF reading TNEF attribute header');
    }

    final id = LittleEndian.getUShort(bytes, offset);
    final type = LittleEndian.getUShort(bytes, offset + 2);
    final length = LittleEndian.getInt(bytes, offset + 4);
    var cur = offset + 8;

    if (cur + length > bytes.length) {
      throw FormatException('TNEF attribute length $length exceeds stream size');
    }

    final data = Uint8List.fromList(bytes.sublist(cur, cur + length));
    cur += length;

    var checksum = 0;
    if (cur + 2 <= bytes.length) {
      checksum = LittleEndian.getUShort(bytes, cur);
      cur += 2;
    }

    final prop = TNEFProperty.getById(id, type);

    if (id == TNEFProperty.idMapiProperties.id || id == TNEFProperty.idAttachment.id) {
      final mapiAttrs = _parseMapiProperties(data);
      return (
        attribute: TNEFMAPIAttribute(
          property: prop,
          type: type,
          data: data,
          checksum: checksum,
          mapiAttributes: mapiAttrs,
        ),
        nextOffset: cur,
      );
    }

    return (
      attribute: TNEFAttribute(
        property: prop,
        type: type,
        data: data,
        checksum: checksum,
      ),
      nextOffset: cur,
    );
  }

  /// Returns text content if this attribute represents a string or text.
  String? get asText {
    if (type == TNEFProperty.typeString || type == TNEFProperty.typeText) {
      // String in TNEF is null-terminated ANSI or UTF-8
      var end = data.indexOf(0);
      if (end == -1) end = data.length;
      return latin1.decode(data.sublist(0, end));
    }
    return null;
  }

  /// Returns DateTime if this attribute represents a date.
  DateTime? get asDate {
    if (type == TNEFProperty.typeDate && data.length >= 14) {
      final bd = ByteData.sublistView(data);
      final year = bd.getUint16(0, Endian.little);
      final month = bd.getUint16(2, Endian.little);
      final day = bd.getUint16(4, Endian.little);
      final hour = bd.getUint16(6, Endian.little);
      final minute = bd.getUint16(8, Endian.little);
      final second = bd.getUint16(10, Endian.little);
      return DateTime.utc(year, month, day, hour, minute, second);
    }
    return null;
  }

  static List<HMEFMAPIAttribute> _parseMapiProperties(Uint8List data) {
    final result = <HMEFMAPIAttribute>[];
    if (data.length < 4) return result;

    var offset = 0;
    final count = LittleEndian.getInt(data, offset);
    offset += 4;

    for (var i = 0; i < count; i++) {
      if (offset + 4 > data.length) break;

      final typeAndMV = LittleEndian.getUShort(data, offset);
      final propId = LittleEndian.getUShort(data, offset + 2);
      offset += 4;

      final isMV = (typeAndMV & 0x1000) != 0;
      final typeId = isMV ? (typeAndMV - 0x1000) : typeAndMV;

      // Check if named property (0x8000..0xFFFF)
      if (propId >= 0x8000 && propId <= 0xFFFF) {
        if (offset + 20 > data.length) break;
        // 16 bytes GUID + 4 bytes kind
        offset += 16;
        final kind = LittleEndian.getInt(data, offset);
        offset += 4;
        if (kind == 0) {
          offset += 4; // property id
        } else {
          if (offset + 4 > data.length) break;
          final nameLen = LittleEndian.getInt(data, offset);
          offset += 4;
          final int padLen = (nameLen + 3) & ~3;
          offset += padLen;
        }
      }

      // Read value
      Uint8List propVal;
      final isVariableLength = typeId == 0x001E || typeId == 0x001F || typeId == 0x0102 || typeId == 0x000D;

      if (isVariableLength || isMV) {
        if (offset + 4 > data.length) break;
        final numValsOrLen = LittleEndian.getInt(data, offset);
        offset += 4;

        if (isMV) {
          // Multivalued count
          final vals = <int>[];
          for (var v = 0; v < numValsOrLen; v++) {
            if (offset + 4 > data.length) break;
            final vlen = LittleEndian.getInt(data, offset);
            offset += 4;
            final int padLen = (vlen + 3) & ~3;
            if (offset + padLen > data.length) break;
            vals.addAll(data.sublist(offset, offset + vlen));
            offset += padLen;
          }
          propVal = Uint8List.fromList(vals);
        } else {
          final int padLen = (numValsOrLen + 3) & ~3;
          if (offset + numValsOrLen > data.length) break;
          propVal = Uint8List.fromList(data.sublist(offset, offset + numValsOrLen));
          offset += (offset + padLen <= data.length) ? padLen : numValsOrLen;
        }
      } else {
        // Fixed length
        int len;
        switch (typeId) {
          case 0x0002: // short
            len = 4; // 2 bytes padded to 4
            break;
          case 0x0003: // long
          case 0x0004: // float
          case 0x000A: // error
          case 0x000B: // boolean
            len = 4;
            break;
          case 0x0005: // double
          case 0x0006: // currency
          case 0x0014: // int64
          case 0x0040: // systime
            len = 8;
            break;
          default:
            len = 4;
        }
        if (offset + len > data.length) break;
        propVal = Uint8List.fromList(data.sublist(offset, offset + len));
        offset += len;
      }

      result.add(HMEFMAPIAttribute(propertyId: propId, typeId: typeId, data: propVal));
    }

    return result;
  }
}

/// A TNEF attribute containing embedded MAPI properties.
class TNEFMAPIAttribute extends TNEFAttribute {
  final List<HMEFMAPIAttribute> mapiAttributes;

  TNEFMAPIAttribute({
    required super.property,
    required super.type,
    required super.data,
    required super.checksum,
    required this.mapiAttributes,
  });
}

/// Represents an individual MAPI property parsed from TNEF.
class HMEFMAPIAttribute {
  final int propertyId;
  final int typeId;
  final Uint8List data;

  HMEFMAPIAttribute({
    required this.propertyId,
    required this.typeId,
    required this.data,
  });

  /// Returns the string representation of this attribute.
  String? get asString {
    if (typeId == 0x001E) {
      // ANSI string
      var end = data.indexOf(0);
      if (end == -1) end = data.length;
      return latin1.decode(data.sublist(0, end));
    } else if (typeId == 0x001F) {
      // Unicode UTF-16LE string
      if (data.length >= 2) {
        final chars = <int>[];
        for (var i = 0; i < data.length - 1; i += 2) {
          final c = data[i] | (data[i + 1] << 8);
          if (c == 0) break;
          chars.add(c);
        }
        return String.fromCharCodes(chars);
      }
    }
    return null;
  }
}

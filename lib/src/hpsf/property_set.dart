// Port of org.apache.poi.hpsf.PropertySet
library;

import 'dart:typed_data';

import '../common/io/little_endian.dart';
import 'class_id.dart';
import 'section.dart';

class PropertySet {
  static const int byteOrderAssertion = 0xFFFE;
  static const int formatAssertion = 0x0000;
  static const int osWin32 = 0x00020A04;

  int byteOrder = byteOrderAssertion;
  int format = formatAssertion;
  int osVersion = osWin32;
  ClassID classID = ClassID();
  final List<Section> sections = [];

  PropertySet({ClassID? classID}) {
    if (classID != null) this.classID = classID;
  }

  Section get firstSection {
    if (sections.isEmpty) {
      final s = Section();
      sections.add(s);
      return s;
    }
    return sections[0];
  }

  static bool isPropertySetStream(Uint8List bytes) {
    if (bytes.length < 28) return false;
    final byteOrder = LittleEndian.getUShort(bytes, 0);
    final format = LittleEndian.getUShort(bytes, 2);
    return byteOrder == byteOrderAssertion && format == formatAssertion;
  }

  factory PropertySet.fromBytes(Uint8List bytes) {
    if (!isPropertySetStream(bytes)) {
      throw const FormatException('Stream não é um PropertySet OLE2 válido.');
    }

    final ps = PropertySet();
    ps.byteOrder = LittleEndian.getUShort(bytes, 0);
    ps.format = LittleEndian.getUShort(bytes, 2);
    ps.osVersion = LittleEndian.getInt(bytes, 4);

    final cid = ClassID();
    cid.read(bytes, 8);
    ps.classID = cid;

    final sectionCount = LittleEndian.getInt(bytes, 24);
    var pos = 28;

    final sectionEntries = <(ClassID, int)>[];
    for (var i = 0; i < sectionCount; i++) {
      if (pos + 20 > bytes.length) break;
      final fmtId = ClassID();
      fmtId.read(bytes, pos);
      final offset = LittleEndian.getInt(bytes, pos + 16);
      sectionEntries.add((fmtId, offset));
      pos += 20;
    }

    for (final entry in sectionEntries) {
      if (entry.$2 < bytes.length) {
        ps.sections.add(Section.read(bytes, entry.$2, formatID: entry.$1));
      }
    }

    return ps;
  }

  Uint8List toBytes() {
    final sCount = sections.length;
    // Cabeçalho: 28 bytes + (sCount * 20 bytes)
    final headerSize = 28 + (sCount * 20);

    final secDataList = <Uint8List>[];
    final secOffsets = <int>[];
    var currentOffset = headerSize;

    for (final sec in sections) {
      secOffsets.add(currentOffset);
      final data = sec.toBytes();
      secDataList.add(data);
      currentOffset += data.length;
    }

    final out = Uint8List(currentOffset);
    LittleEndian.putUShort(out, 0, byteOrder);
    LittleEndian.putUShort(out, 2, format);
    LittleEndian.putInt(out, 4, osVersion);

    // Escrever classID nos bytes 8..23
    final cidBytes = classID.bytes;
    // Data1..Data4 conforme formato OLE CLSID
    out[8] = cidBytes[3];
    out[9] = cidBytes[2];
    out[10] = cidBytes[1];
    out[11] = cidBytes[0];
    out[12] = cidBytes[5];
    out[13] = cidBytes[4];
    out[14] = cidBytes[7];
    out[15] = cidBytes[6];
    out.setRange(16, 24, cidBytes.sublist(8, 16));

    LittleEndian.putInt(out, 24, sCount);

    var pos = 28;
    for (var i = 0; i < sCount; i++) {
      final fmtIdBytes = sections[i].formatID.bytes;
      out[pos] = fmtIdBytes[3];
      out[pos + 1] = fmtIdBytes[2];
      out[pos + 2] = fmtIdBytes[1];
      out[pos + 3] = fmtIdBytes[0];
      out[pos + 4] = fmtIdBytes[5];
      out[pos + 5] = fmtIdBytes[4];
      out[pos + 6] = fmtIdBytes[7];
      out[pos + 7] = fmtIdBytes[6];
      out.setRange(pos + 8, pos + 16, fmtIdBytes.sublist(8, 16));
      LittleEndian.putInt(out, pos + 16, secOffsets[i]);
      pos += 20;
    }

    for (var i = 0; i < sCount; i++) {
      out.setRange(secOffsets[i], secOffsets[i] + secDataList[i].length, secDataList[i]);
    }

    return out;
  }
}

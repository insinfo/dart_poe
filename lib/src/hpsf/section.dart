// Port of org.apache.poi.hpsf.Section
library;

import 'dart:typed_data';

import '../common/io/little_endian.dart';
import 'class_id.dart';
import 'variant.dart';

class Section {
  ClassID formatID;
  final Map<int, dynamic> properties = {};

  Section({ClassID? formatID}) : formatID = formatID ?? ClassID();

  dynamic getProperty(int id) => properties[id];

  void setProperty(int id, dynamic value) {
    if (value == null) {
      properties.remove(id);
    } else {
      properties[id] = value;
    }
  }

  /// Lê a seção a partir de [bytes] iniciando em [offset].
  factory Section.read(Uint8List bytes, int offset, {ClassID? formatID}) {
    final s = Section(formatID: formatID);
    if (offset + 8 > bytes.length) return s;

    final sectionSize = LittleEndian.getInt(bytes, offset);
    final propCount = LittleEndian.getInt(bytes, offset + 4);

    final entries = <(int, int)>[];
    var pos = offset + 8;
    for (var i = 0; i < propCount; i++) {
      if (pos + 8 > bytes.length) break;
      final id = LittleEndian.getInt(bytes, pos);
      final pOffset = LittleEndian.getInt(bytes, pos + 4);
      entries.add((id, pOffset));
      pos += 8;
    }

    for (final entry in entries) {
      final valOffset = offset + entry.$2;
      if (valOffset < bytes.length && valOffset < offset + sectionSize) {
        final (val, _) = Variant.read(bytes, valOffset);
        if (val != null) {
          s.properties[entry.$1] = val;
        }
      }
    }

    return s;
  }

  /// Serializa a seção para bytes, alinhando valores a múltiplos de 4 bytes.
  Uint8List toBytes() {
    final propList = properties.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final propCount = propList.length;

    // Cabeçalho da seção: 4 (tamanho) + 4 (contagem) + propCount * 8
    final headerSize = 8 + (propCount * 8);

    final valuesBuilder = BytesBuilder(copy: false);
    final offsets = <int>[];

    for (final entry in propList) {
      offsets.add(headerSize + valuesBuilder.length);
      final valBytes = Variant.write(entry.value);
      valuesBuilder.add(valBytes);
      // Alinhar a múltiplo de 4 bytes
      final remainder = valBytes.length % 4;
      if (remainder != 0) {
        valuesBuilder.add(Uint8List(4 - remainder));
      }
    }

    final valuesBytes = valuesBuilder.toBytes();
    final totalSize = headerSize + valuesBytes.length;

    final result = Uint8List(totalSize);
    LittleEndian.putInt(result, 0, totalSize);
    LittleEndian.putInt(result, 4, propCount);

    var pos = 8;
    for (var i = 0; i < propCount; i++) {
      LittleEndian.putInt(result, pos, propList[i].key);
      LittleEndian.putInt(result, pos + 4, offsets[i]);
      pos += 8;
    }

    result.setRange(headerSize, totalSize, valuesBytes);
    return result;
  }
}

// Port of org.apache.poi.poifs.property.Property
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../common/io/little_endian.dart';

enum PropertyType {
  empty(0),
  directory(1),
  document(2),
  root(5);

  final int value;
  const PropertyType(this.value);

  static PropertyType fromValue(int v) {
    return PropertyType.values.firstWhere((t) => t.value == v,
        orElse: () => PropertyType.empty);
  }
}

abstract class Property {
  static const int propertySize = 128;

  String name;
  PropertyType type;
  int nodeColor; // 0=red, 1=black
  int previousChildIndex;
  int nextChildIndex;
  int childPropertyIndex;
  int startBlock;
  int size;

  Property({
    required this.name,
    required this.type,
    this.nodeColor = 1,
    this.previousChildIndex = -1,
    this.nextChildIndex = -1,
    this.childPropertyIndex = -1,
    this.startBlock = -2,
    this.size = 0,
  });

  bool get isDirectory => type == PropertyType.directory || type == PropertyType.root;
  bool get isDocument => type == PropertyType.document;

  factory Property.parse(Uint8List data, int offset) {
    final nameLen = LittleEndian.getShort(data, offset + 64);
    var name = '';
    if (nameLen > 2) {
      final nameBytes = data.sublist(offset, offset + nameLen - 2);
      name = utf8.decode(nameBytes, allowMalformed: true).replaceAll('\x00', '');
      // UTF-16LE decoding se contiver caracteres nulos em alternancia
      if (name.isEmpty || nameBytes.length % 2 == 0) {
        final chars = <int>[];
        for (var i = 0; i < nameBytes.length - 1; i += 2) {
          final ch = LittleEndian.getUShort(nameBytes, i);
          if (ch != 0) chars.add(ch);
        }
        if (chars.isNotEmpty) name = String.fromCharCodes(chars);
      }
    }

    final typeVal = LittleEndian.getUByte(data, offset + 66);
    final type = PropertyType.fromValue(typeVal);
    final nodeColor = LittleEndian.getUByte(data, offset + 67);
    final prev = LittleEndian.getInt(data, offset + 68);
    final next = LittleEndian.getInt(data, offset + 72);
    final child = LittleEndian.getInt(data, offset + 76);
    final startBlock = LittleEndian.getInt(data, offset + 116);
    final size = LittleEndian.getInt(data, offset + 120);

    switch (type) {
      case PropertyType.directory:
        return DirectoryProperty(
          name: name,
          nodeColor: nodeColor,
          previousChildIndex: prev,
          nextChildIndex: next,
          childPropertyIndex: child,
          startBlock: startBlock,
          size: size,
        );
      case PropertyType.root:
        return RootProperty(
          name: name,
          nodeColor: nodeColor,
          previousChildIndex: prev,
          nextChildIndex: next,
          childPropertyIndex: child,
          startBlock: startBlock,
          size: size,
        );
      case PropertyType.document:
        return DocumentProperty(
          name: name,
          nodeColor: nodeColor,
          previousChildIndex: prev,
          nextChildIndex: next,
          childPropertyIndex: child,
          startBlock: startBlock,
          size: size,
        );
      default:
        return EmptyProperty(name: name);
    }
  }

  Uint8List toBytes() {
    final buf = Uint8List(128);
    // encode UTF-16LE name
    var idx = 0;
    for (final charCode in name.codeUnits) {
      if (idx >= 62) break;
      LittleEndian.putUShort(buf, idx, charCode);
      idx += 2;
    }
    LittleEndian.putUShort(buf, idx, 0); // null term
    idx += 2;
    LittleEndian.putUShort(buf, 64, idx); // name size bytes

    buf[66] = type.value;
    buf[67] = nodeColor;
    LittleEndian.putInt(buf, 68, previousChildIndex);
    LittleEndian.putInt(buf, 72, nextChildIndex);
    LittleEndian.putInt(buf, 76, childPropertyIndex);
    LittleEndian.putInt(buf, 116, startBlock);
    LittleEndian.putInt(buf, 120, size);
    return buf;
  }
}

class DirectoryProperty extends Property {
  final List<Property> children = [];

  DirectoryProperty({
    required super.name,
    super.type = PropertyType.directory,
    super.nodeColor,
    super.previousChildIndex,
    super.nextChildIndex,
    super.childPropertyIndex,
    super.startBlock,
    super.size,
  });
}

class RootProperty extends DirectoryProperty {
  RootProperty({
    super.name = 'Root Entry',
    super.nodeColor,
    super.previousChildIndex,
    super.nextChildIndex,
    super.childPropertyIndex,
    super.startBlock,
    super.size,
  }) : super(type: PropertyType.root);
}

class DocumentProperty extends Property {
  DocumentProperty({
    required super.name,
    super.nodeColor,
    super.previousChildIndex,
    super.nextChildIndex,
    super.childPropertyIndex,
    super.startBlock,
    super.size,
  }) : super(type: PropertyType.document);
}

class EmptyProperty extends Property {
  EmptyProperty({super.name = ''})
      : super(type: PropertyType.empty, startBlock: -1, size: 0);
}

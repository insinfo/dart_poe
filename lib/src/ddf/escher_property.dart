// Port of org.apache.poi.ddf.EscherProperty
library;

import 'dart:typed_data';

/// Base class for properties stored in an [EscherOptRecord].
class EscherProperty {
  final int id;
  final bool isComplex;
  final bool isBlipId;
  final int propertyValue;
  final Uint8List? complexData;

  EscherProperty({
    required this.id,
    required this.isComplex,
    required this.isBlipId,
    required this.propertyValue,
    this.complexData,
  });

  int get propertyNumber => id & 0x3FFF;

  @override
  String toString() => 'EscherProperty(id: 0x${id.toRadixString(16)}, val: $propertyValue, complex: $isComplex)';
}

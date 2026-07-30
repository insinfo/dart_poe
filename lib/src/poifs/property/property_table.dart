// Port of org.apache.poi.poifs.property.PropertyTable
library;

import 'dart:typed_data';

import 'property.dart';

class PropertyTable {
  final RootProperty root;
  final List<Property> _properties;

  PropertyTable._(this.root, this._properties);

  RootProperty get rootProperty => root;
  List<Property> get properties => List.unmodifiable(_properties);

  static PropertyTable parse(Uint8List propertyData) {
    final count = propertyData.length ~/ Property.propertySize;
    final props = <Property>[];

    for (var i = 0; i < count; i++) {
      props.add(Property.parse(propertyData, i * Property.propertySize));
    }

    if (props.isEmpty || props[0] is! RootProperty) {
      throw const FormatException('Tabela de propriedades invalida (RootProperty ausente).');
    }

    final root = props[0] as RootProperty;
    _populateChildren(props, root);

    return PropertyTable._(root, props);
  }

  static void _populateChildren(List<Property> allProps, DirectoryProperty dir) {
    final startIdx = dir.childPropertyIndex;
    if (startIdx < 0 || startIdx >= allProps.length) return;

    final visited = <int>{};
    void traverse(int idx) {
      if (idx < 0 || idx >= allProps.length || visited.contains(idx)) return;
      visited.add(idx);
      final node = allProps[idx];
      if (node.type != PropertyType.empty) {
        dir.children.add(node);
        if (node is DirectoryProperty) {
          _populateChildren(allProps, node);
        }
      }
      traverse(node.previousChildIndex);
      traverse(node.nextChildIndex);
    }

    traverse(startIdx);
  }

  Uint8List toBytes() {
    final size = _properties.length * Property.propertySize;
    final buf = Uint8List(size);
    for (var i = 0; i < _properties.length; i++) {
      buf.setRange(i * 128, (i + 1) * 128, _properties[i].toBytes());
    }
    return buf;
  }
}

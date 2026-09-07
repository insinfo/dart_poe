// Port of org.apache.poi.hmef.Attachment
library;

import 'dart:typed_data';

import 'tnef_attribute.dart';
import 'tnef_property.dart';

/// Represents an attachment within an [HMEFMessage] (TNEF / `winmail.dat`).
class HMEFAttachment {
  final List<TNEFAttribute> attributes = [];
  final List<HMEFMAPIAttribute> mapiAttributes = [];

  void addAttribute(TNEFAttribute attr) {
    attributes.add(attr);
    if (attr is TNEFMAPIAttribute) {
      mapiAttributes.addAll(attr.mapiAttributes);
    }
  }

  /// Returns the attachment attribute with the given property ID, or null.
  TNEFAttribute? getAttribute(int id) {
    for (final attr in attributes) {
      if (attr.property.id == id) return attr;
    }
    return null;
  }

  /// Returns the attachment MAPI attribute with the given property ID, or null.
  HMEFMAPIAttribute? getMAPIAttribute(int id) {
    for (final attr in mapiAttributes) {
      if (attr.propertyId == id) return attr;
    }
    return null;
  }

  /// Returns the short attachment filename.
  String? get filename =>
      getAttribute(TNEFProperty.idAttachTitle.id)?.asText ??
      getMAPIAttribute(0x3707)?.asString;

  /// Returns the long attachment filename.
  String? get longFilename =>
      getMAPIAttribute(0x3704)?.asString ?? filename;

  /// Returns the attachment file extension.
  String? get extension => getMAPIAttribute(0x370E)?.asString;

  /// Returns when the attachment was modified, if available.
  DateTime? get modifiedDate =>
      getAttribute(TNEFProperty.idAttachModifyDate.id)?.asDate;

  /// Returns the binary contents of the attachment.
  Uint8List? get contents {
    final attr = getAttribute(TNEFProperty.idAttachData.id);
    if (attr != null) return attr.data;
    final mapiAttr = getMAPIAttribute(0x3701);
    if (mapiAttr != null) return mapiAttr.data;
    return null;
  }

  @override
  String toString() => 'HMEFAttachment(filename: $longFilename, size: ${contents?.length ?? 0})';
}

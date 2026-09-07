// Port of org.apache.poi.hmef.HMEFMessage
library;

import 'dart:typed_data';

import '../common/io/little_endian.dart';
import 'compressed_rtf.dart';
import 'hmef_attachment.dart';
import 'tnef_attribute.dart';
import 'tnef_property.dart';

/// HMEF - Pure Dart implementation of the Microsoft TNEF message
/// encoding format (aka `winmail.dat`).
///
/// See:
/// - [MS-OXTNEF]: Transport Neutral Encapsulation Format
/// - Apache POI: `org.apache.poi.hmef.HMEFMessage`
class HMEFMessage {
  static const int headerSignature = 0x223E9F78;

  final int fileId;
  final List<TNEFAttribute> messageAttributes = [];
  final List<HMEFMAPIAttribute> mapiAttributes = [];
  final List<HMEFAttachment> attachments = [];

  HMEFMessage._(this.fileId);

  /// Opens and parses a TNEF stream (`winmail.dat`).
  factory HMEFMessage.fromBytes(Uint8List bytes) {
    if (bytes.length < 6) {
      throw FormatException('File too small to be a valid TNEF message');
    }

    final sig = LittleEndian.getInt(bytes, 0);
    if (sig != headerSignature) {
      throw FormatException(
        'TNEF signature not detected: expected 0x${headerSignature.toRadixString(16)}, got 0x${sig.toRadixString(16)}',
      );
    }

    final fileId = LittleEndian.getUShort(bytes, 4);
    final msg = HMEFMessage._(fileId);

    var offset = 6;
    while (offset < bytes.length) {
      final level = bytes[offset++];
      if (level == 0 || level == 0xFF || level == 0x0D || level == 0x0A) {
        // EOF or trailing padding
        break;
      }

      final res = TNEFAttribute.readFrom(bytes, offset);
      offset = res.nextOffset;
      final attr = res.attribute;

      if (level == TNEFProperty.levelMessage) {
        msg.messageAttributes.add(attr);
        if (attr is TNEFMAPIAttribute) {
          msg.mapiAttributes.addAll(attr.mapiAttributes);
        }
      } else if (level == TNEFProperty.levelAttachment) {
        if (msg.attachments.isEmpty || attr.property.id == TNEFProperty.idAttachRenderData.id) {
          msg.attachments.add(HMEFAttachment());
        }
        msg.attachments.last.addAttribute(attr);
      }
    }

    return msg;
  }

  /// Returns the message TNEF attribute with the given property ID, or null.
  TNEFAttribute? getAttribute(int id) {
    for (final attr in messageAttributes) {
      if (attr.property.id == id) return attr;
    }
    return null;
  }

  /// Returns the message MAPI attribute with the given property ID, or null.
  HMEFMAPIAttribute? getMAPIAttribute(int id) {
    for (final attr in mapiAttributes) {
      if (attr.propertyId == id) return attr;
    }
    return null;
  }

  /// Returns the Message Subject, or null if not set.
  String? get subject {
    final tnefSub = getAttribute(TNEFProperty.idSubject.id)?.asText;
    if (tnefSub != null && tnefSub.isNotEmpty) return tnefSub;
    return getMAPIAttribute(0x0037)?.asString ?? getMAPIAttribute(0x0070)?.asString;
  }

  /// Returns the Message Plain Text Body, or null if not set.
  String? get bodyText {
    final tnefBody = getAttribute(TNEFProperty.idBody.id)?.asText;
    if (tnefBody != null && tnefBody.isNotEmpty) return tnefBody;
    return getMAPIAttribute(0x1000)?.asString;
  }

  /// Returns the Message Compressed RTF Body (decompressed to String), or null if not set.
  String? get bodyRtf {
    final rtfAttr = getMAPIAttribute(0x1009); // PR_RTF_COMPRESSED
    if (rtfAttr != null && rtfAttr.data.isNotEmpty) {
      try {
        return CompressedRTF().decompressToString(rtfAttr.data);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Returns the message submission or creation date, if available.
  DateTime? get sentDate =>
      getAttribute(TNEFProperty.idDateSent.id)?.asDate ??
      getAttribute(TNEFProperty.idDateModified.id)?.asDate;

  @override
  String toString() =>
      'HMEFMessage(subject: $subject, attachments: ${attachments.length}, attributes: ${messageAttributes.length})';
}

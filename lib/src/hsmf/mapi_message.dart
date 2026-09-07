// Port of org.apache.poi.hsmf.MAPIMessage
library;

import 'dart:convert';
import 'dart:typed_data';

import '../hpsf/variant.dart';
import '../poifs/filesystem/poifs_file_system.dart';
import '../poifs/property/property.dart';
import 'attachment.dart';
import 'mapi_property.dart';

class MAPIMessage {
  final POIFSFileSystem fs;

  String? subject;
  String? textBody;
  String? htmlBody;
  String? senderName;
  String? senderEmail;
  String? displayTo;
  String? displayCc;
  String? displayBcc;
  DateTime? messageDate;
  final List<Attachment> _attachments = [];
  final List<Recipient> _recipients = [];

  MAPIMessage._(this.fs) {
    _parseMessage();
  }

  factory MAPIMessage.fromBytes(Uint8List bytes) {
    final fs = POIFSFileSystem.open(bytes);
    return MAPIMessage._(fs);
  }

  factory MAPIMessage.fromFileSystem(POIFSFileSystem fs) {
    return MAPIMessage._(fs);
  }

  List<Attachment> get attachments => List.unmodifiable(_attachments);
  List<Recipient> get recipients => List.unmodifiable(_recipients);

  void _parseMessage() {
    for (final prop in fs.root.children) {
      if (prop is DirectoryProperty) {
        final upper = prop.name.toUpperCase();
        if (upper.startsWith('__ATTACH_VERSION1.0_')) {
          _parseAttachment(prop);
        } else if (upper.startsWith('__RECIP_VERSION1.0_')) {
          _parseRecipient(prop);
        }
      } else if (prop is DocumentProperty) {
        _parseRootProperty(prop);
      }
    }
  }

  void _parseRootProperty(DocumentProperty prop) {
    final chunk = _parseChunk(prop);
    if (chunk == null) return;

    switch (chunk.propId) {
      case MAPIProperty.subject:
        subject = chunk.asString();
      case MAPIProperty.body:
        textBody = chunk.asString();
      case MAPIProperty.bodyHtml:
        htmlBody = chunk.asString();
      case MAPIProperty.sentRepresentingName:
        senderName = chunk.asString();
      case MAPIProperty.senderEmailAddress:
        senderEmail = chunk.asString();
      case MAPIProperty.displayTo:
        displayTo = chunk.asString();
      case MAPIProperty.displayCc:
        displayCc = chunk.asString();
      case MAPIProperty.displayBcc:
        displayBcc = chunk.asString();
      case MAPIProperty.clientSubmitTime:
      case MAPIProperty.messageDeliveryTime:
        messageDate ??= chunk.asDateTime();
    }
  }

  void _parseAttachment(DirectoryProperty dir) {
    String? filename;
    Uint8List? data;
    String? mime;

    for (final child in dir.children) {
      if (child is DocumentProperty) {
        final chunk = _parseChunk(child);
        if (chunk == null) continue;
        switch (chunk.propId) {
          case MAPIProperty.attachLongFilename:
            filename = chunk.asString();
          case MAPIProperty.attachFilename:
            filename ??= chunk.asString();
          case MAPIProperty.attachData:
            data = chunk.data;
          case MAPIProperty.attachMimeTag:
            mime = chunk.asString();
        }
      }
    }

    if (data != null) {
      _attachments.add(Attachment(
        filename: filename ?? 'attachment',
        data: data,
        mimeType: mime,
      ));
    }
  }

  void _parseRecipient(DirectoryProperty dir) {
    String? name;
    String? email;

    for (final child in dir.children) {
      if (child is DocumentProperty) {
        final chunk = _parseChunk(child);
        if (chunk == null) continue;
        switch (chunk.propId) {
          case MAPIProperty.recipientDisplayName:
            name = chunk.asString();
          case MAPIProperty.recipientEmailAddress:
            email = chunk.asString();
        }
      }
    }

    if (name != null || email != null) {
      _recipients.add(Recipient(name: name, email: email));
    }
  }

  _ChunkInfo? _parseChunk(DocumentProperty prop) {
    final name = prop.name;
    // Formato: __substg1.0_PPPPXXXX
    if (!name.startsWith('__substg1.0_') || name.length < 20) return null;
    final hexPart = name.substring(12);
    if (hexPart.length < 8) return null;

    final propIdHex = hexPart.substring(0, 4);
    final propTypeHex = hexPart.substring(4, 8);

    final propId = int.tryParse(propIdHex, radix: 16);
    final propType = int.tryParse(propTypeHex, radix: 16);
    if (propId == null || propType == null) return null;

    final data = fs.getPropertyData(prop);
    return _ChunkInfo(propId, propType, data);
  }
}

class _ChunkInfo {
  final int propId;
  final int propType;
  final Uint8List data;

  _ChunkInfo(this.propId, this.propType, this.data);

  String? asString() {
    if (propType == MAPIProperty.typeUnicodeString) {
      final numChars = data.length ~/ 2;
      final chars = List<int>.generate(
        numChars,
        (i) => (data[i * 2 + 1] << 8) | data[i * 2],
      );
      while (chars.isNotEmpty && chars.last == 0) {
        chars.removeLast();
      }
      return String.fromCharCodes(chars);
    } else if (propType == MAPIProperty.typeAnsiString) {
      var len = data.length;
      while (len > 0 && data[len - 1] == 0) {
        len--;
      }
      try {
        return utf8.decode(data.sublist(0, len));
      } catch (_) {
        return latin1.decode(data.sublist(0, len));
      }
    }
    return null;
  }

  DateTime? asDateTime() {
    if (propType == MAPIProperty.typeSystime && data.length >= 8) {
      final low = ByteData.sublistView(data, 0, 4).getUint32(0, Endian.little);
      final high = ByteData.sublistView(data, 4, 8).getUint32(0, Endian.little);
      final fileTime = (high * 4294967296) + low;
      return Variant.filetimeToDateTime(fileTime);
    }
    return null;
  }
}

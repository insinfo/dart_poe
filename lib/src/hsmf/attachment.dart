// Port of org.apache.poi.hsmf.datatypes.AttachmentChunks
library;

import 'dart:typed_data';

class Attachment {
  final String filename;
  final Uint8List data;
  final String? mimeType;

  Attachment({
    required this.filename,
    required this.data,
    this.mimeType,
  });

  int get size => data.length;
}

class Recipient {
  final String? name;
  final String? email;

  Recipient({
    this.name,
    this.email,
  });

  @override
  String toString() => name != null && email != null
      ? '$name <$email>'
      : (name ?? email ?? '');
}

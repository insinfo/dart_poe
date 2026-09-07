// Port of org.apache.poi.hpbf.HPBFDocument
// Publisher .pub binary format reader via OLE2/POIFS
library;

import 'dart:typed_data';

import '../poifs/filesystem/poifs_file_system.dart';
import '../poifs/property/property.dart';

/// A text section in a Publisher document.
class HPBFTextSection {
  final String text;

  HPBFTextSection(this.text);

  @override
  String toString() => text;
}

/// Publisher .pub binary document reader.
/// Reads OLE2 containers with "Contents" stream and extracts text content.
/// Publisher stores text in the "Quill" sub-storage within "QuillSub" > "CONTENTS" stream,
/// or sometimes in a top-level "Contents" stream.
class HPBFDocument {
  final POIFSFileSystem _fs;
  late final List<HPBFTextSection> _textSections;
  late final String _text;

  HPBFDocument._(this._fs) {
    _parse();
  }

  factory HPBFDocument.fromBytes(Uint8List bytes) {
    final fs = POIFSFileSystem.open(bytes);
    return HPBFDocument._(fs);
  }

  factory HPBFDocument.fromFileSystem(POIFSFileSystem fs) {
    return HPBFDocument._(fs);
  }

  /// Full extracted text.
  String get text => _text;

  /// Text sections.
  List<HPBFTextSection> get textSections => List.unmodifiable(_textSections);

  void _parse() {
    // Try to find text in known locations:
    // 1. "Quill" > "QuillSub" > "CONTENTS" (primary text storage)
    // 2. "Contents" stream at root level
    // 3. Any stream that contains readable text

    String? extractedText;

    // Try Quill sub-storage path
    extractedText = _tryReadQuillContents();

    // Fallback to root "Contents" stream
    extractedText ??= _tryReadStream('Contents');

    if (extractedText == null || extractedText.isEmpty) {
      // Try to find any readable text in document streams
      extractedText = _tryExtractAnyText();
    }

    _text = extractedText ?? '';
    _textSections = _text.isNotEmpty
        ? _text
            .split('\r')
            .where((s) => s.trim().isNotEmpty)
            .map((s) => HPBFTextSection(s.trim()))
            .toList()
        : [];
  }

  String? _tryReadQuillContents() {
    // Look for Quill directory in root children
    for (final prop in _fs.root.children) {
      if (prop is DirectoryProperty && prop.name == 'Quill') {
        // Look for QuillSub within Quill
        for (final child in prop.children) {
          if (child is DirectoryProperty && child.name == 'QuillSub') {
            // Look for CONTENTS
            for (final subChild in child.children) {
              if (subChild is DocumentProperty && subChild.name == 'CONTENTS') {
                final data = _fs.getPropertyData(subChild);
                return _extractTextFromQuill(data);
              }
            }
          }
        }
      }
    }
    return null;
  }

  String? _tryReadStream(String name) {
    for (final prop in _fs.root.children) {
      if (prop is DocumentProperty && prop.name == name) {
        final data = _fs.getPropertyData(prop);
        // Try as UTF-16LE first, then ANSI
        return _tryDecodeText(data);
      }
    }
    return null;
  }

  String? _tryExtractAnyText() {
    // Scan all document properties for readable text
    for (final prop in _fs.root.children) {
      if (prop is DocumentProperty && prop.size > 0) {
        final data = _fs.getPropertyData(prop);
        final text = _tryDecodeText(data);
        if (text != null && text.length > 10) {
          return text;
        }
      }
    }
    return null;
  }

  /// Extract text from Quill CONTENTS stream.
  /// The Quill format stores text as a series of UTF-16LE characters
  /// preceded by a small header.
  String _extractTextFromQuill(Uint8List data) {
    // Quill CONTENTS starts with a header, then UTF-16LE text
    // The header size varies but typically the text starts after
    // some initial bytes. We scan for valid text characters.
    if (data.length < 4) return '';

    // Try to detect UTF-16LE text by looking for ASCII-range chars
    // with zero high bytes
    final sb = StringBuffer();
    for (var i = 0; i + 1 < data.length; i += 2) {
      final ch = (data[i + 1] << 8) | data[i];
      if (ch == 0) continue;
      if (ch == 0x0D || ch == 0x0A || (ch >= 0x20 && ch < 0xFFFE)) {
        sb.writeCharCode(ch);
      }
    }

    return sb.toString();
  }

  String? _tryDecodeText(Uint8List data) {
    if (data.isEmpty) return null;

    // Check for UTF-16LE BOM or pattern
    if (data.length >= 2) {
      var utf16Score = 0;
      var ansiScore = 0;
      final checkLen = data.length < 100 ? data.length : 100;

      for (var i = 0; i + 1 < checkLen; i += 2) {
        final ch = (data[i + 1] << 8) | data[i];
        if (ch >= 0x20 && ch < 0x7F) utf16Score++;
      }
      for (var i = 0; i < checkLen; i++) {
        if (data[i] >= 0x20 && data[i] < 0x7F) ansiScore++;
      }

      if (utf16Score > ansiScore ~/ 2 && utf16Score > 5) {
        // Likely UTF-16LE
        final sb = StringBuffer();
        for (var i = 0; i + 1 < data.length; i += 2) {
          final ch = (data[i + 1] << 8) | data[i];
          if (ch == 0) continue;
          if (ch == 0x0D || ch == 0x0A || (ch >= 0x20 && ch < 0xFFFE)) {
            sb.writeCharCode(ch);
          }
        }
        return sb.toString();
      }
    }

    // Try ANSI
    final sb = StringBuffer();
    for (var i = 0; i < data.length; i++) {
      final ch = data[i];
      if (ch == 0) continue;
      if (ch == 0x0D || ch == 0x0A || (ch >= 0x20 && ch < 0xFF)) {
        sb.writeCharCode(ch);
      }
    }
    return sb.isEmpty ? null : sb.toString();
  }
}

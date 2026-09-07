// Port of org.apache.poi.hslf.usermodel.HSLFSlideShow
// PowerPoint 97-2003 (.ppt) binary format reader via OLE2/POIFS
library;

import 'dart:typed_data';

import '../poifs/filesystem/poifs_file_system.dart';
import '../poifs/property/property.dart';
import '../common/io/little_endian.dart';

/// Record types in PowerPoint binary format.
class PPTRecordType {
  PPTRecordType._();

  static const int document = 1000;
  static const int slideListWithText = 4080;
  static const int slide = 1006;
  static const int slideAtom = 1007;
  static const int textHeader = 3999;
  static const int textChars = 4000; // Unicode text
  static const int textBytes = 4008; // ANSI text
  static const int endDocument = 1001;
  static const int slidePersistAtom = 1011;
  static const int userEditAtom = 4085;
  static const int currentUserAtom = 4086;
  static const int headerFooter = 4057;
  static const int cString = 4026;
}

/// A record header in the PowerPoint binary stream.
class PPTRecord {
  final int recVer; // 4 bits
  final int recInstance; // 12 bits
  final int recType; // 16 bits
  final int recLen; // 32 bits
  final int dataOffset; // offset to data in stream

  PPTRecord({
    required this.recVer,
    required this.recInstance,
    required this.recType,
    required this.recLen,
    required this.dataOffset,
  });

  bool get isContainer => recVer == 0x0F;

  factory PPTRecord.parse(Uint8List data, int offset) {
    final verInst = LittleEndian.getUShort(data, offset);
    final recVer = verInst & 0x0F;
    final recInstance = (verInst >> 4) & 0x0FFF;
    final recType = LittleEndian.getUShort(data, offset + 2);
    final recLen = LittleEndian.getInt(data, offset + 4);
    return PPTRecord(
      recVer: recVer,
      recInstance: recInstance,
      recType: recType,
      recLen: recLen < 0 ? 0 : recLen,
      dataOffset: offset + 8,
    );
  }
}

/// Represents a slide in the PowerPoint presentation.
class HSLFSlide {
  final int slideNumber;
  final List<String> textRuns;

  HSLFSlide({
    required this.slideNumber,
    List<String>? textRuns,
  }) : textRuns = textRuns ?? [];

  /// The title of the slide (first text run, if any).
  String? get title => textRuns.isNotEmpty ? textRuns.first : null;

  /// Full text of the slide, joining all text runs.
  String get text => textRuns.join('\n');
}

/// PowerPoint .ppt binary presentation reader.
/// Reads OLE2 containers with "PowerPoint Document" stream,
/// parses record tree, and extracts slides and text.
class HSLFSlideShow {
  final POIFSFileSystem _fs;
  late final List<HSLFSlide> _slides;

  HSLFSlideShow._(this._fs) {
    _parse();
  }

  factory HSLFSlideShow.fromBytes(Uint8List bytes) {
    final fs = POIFSFileSystem.open(bytes);
    return HSLFSlideShow._(fs);
  }

  factory HSLFSlideShow.fromFileSystem(POIFSFileSystem fs) {
    return HSLFSlideShow._(fs);
  }

  /// List of slides in the presentation.
  List<HSLFSlide> get slides => List.unmodifiable(_slides);

  /// Number of slides.
  int get slideCount => _slides.length;

  void _parse() {
    // Find "PowerPoint Document" stream
    final pptData = _findStream('PowerPoint Document');
    if (pptData == null) {
      throw FormatException(
          'Stream "PowerPoint Document" not found in OLE2 container.');
    }

    _slides = _parseSlides(pptData);
  }

  Uint8List? _findStream(String name) {
    for (final prop in _fs.root.children) {
      if (prop is DocumentProperty && prop.name == name) {
        return _fs.getPropertyData(prop);
      }
    }
    return null;
  }

  /// Parse the record tree to extract slides and their text.
  /// Strategy: Find SlideListWithText records which contain TextHeaderAtom
  /// followed by TextCharsAtom (Unicode) or TextBytesAtom (ANSI).
  List<HSLFSlide> _parseSlides(Uint8List data) {
    final allTexts = <List<String>>[];
    var currentTexts = <String>[];
    var inSlideList = false;

    var offset = 0;
    while (offset + 8 <= data.length) {
      final rec = PPTRecord.parse(data, offset);
      if (rec.recLen < 0) break;

      // Safety check to avoid infinite loops
      final nextOffset = rec.isContainer
          ? rec.dataOffset // enter container
          : rec.dataOffset + rec.recLen; // skip atom

      if (nextOffset <= offset) break;
      if (nextOffset > data.length) break;

      switch (rec.recType) {
        case PPTRecordType.slideListWithText:
          inSlideList = true;
          // Enter the container
          offset = rec.dataOffset;
          continue;

        case PPTRecordType.textHeader:
          // TextHeaderAtom: recLen=4, data is int32 textType
          // Type 0 = title, Type 1 = body, etc.
          if (inSlideList) {
            // A new text block starts — don't need to process the type for basic extraction
          }
          break;

        case PPTRecordType.textChars:
          // Unicode text (UTF-16LE)
          if (inSlideList && rec.recLen > 0) {
            final charCount = rec.recLen ~/ 2;
            final sb = StringBuffer();
            for (var i = 0; i < charCount; i++) {
              final byteOff = rec.dataOffset + i * 2;
              if (byteOff + 1 >= data.length) break;
              final ch = (data[byteOff + 1] << 8) | data[byteOff];
              if (ch == 0x0D) {
                sb.write('\n');
              } else {
                sb.writeCharCode(ch);
              }
            }
            currentTexts.add(sb.toString());
          }
          break;

        case PPTRecordType.textBytes:
          // ANSI text
          if (inSlideList && rec.recLen > 0) {
            final sb = StringBuffer();
            for (var i = 0; i < rec.recLen; i++) {
              final byteOff = rec.dataOffset + i;
              if (byteOff >= data.length) break;
              final ch = data[byteOff];
              if (ch == 0x0D) {
                sb.write('\n');
              } else {
                sb.writeCharCode(ch);
              }
            }
            currentTexts.add(sb.toString());
          }
          break;

        case PPTRecordType.slidePersistAtom:
          // A new slide persist atom — save current texts as a slide
          if (currentTexts.isNotEmpty) {
            allTexts.add(currentTexts);
            currentTexts = <String>[];
          }
          break;

        case PPTRecordType.endDocument:
          inSlideList = false;
          break;
      }

      offset = nextOffset;
    }

    // Don't forget the last slide's texts
    if (currentTexts.isNotEmpty) {
      allTexts.add(currentTexts);
    }

    // If no SlideListWithText was found, try flat text extraction
    if (allTexts.isEmpty) {
      final flatTexts = _flatExtractText(data);
      if (flatTexts.isNotEmpty) {
        // Group texts into a single slide
        return [
          HSLFSlide(slideNumber: 1, textRuns: flatTexts),
        ];
      }
    }

    return List.generate(allTexts.length, (i) {
      return HSLFSlide(slideNumber: i + 1, textRuns: allTexts[i]);
    });
  }

  /// Fallback: scan all records for TextChars/TextBytes atoms.
  List<String> _flatExtractText(Uint8List data) {
    final texts = <String>[];
    var offset = 0;

    while (offset + 8 <= data.length) {
      final rec = PPTRecord.parse(data, offset);
      if (rec.recLen < 0) break;

      final nextOffset = rec.isContainer
          ? rec.dataOffset
          : rec.dataOffset + rec.recLen;

      if (nextOffset <= offset || nextOffset > data.length) break;

      if (rec.recType == PPTRecordType.textChars && rec.recLen > 0) {
        final charCount = rec.recLen ~/ 2;
        final sb = StringBuffer();
        for (var i = 0; i < charCount; i++) {
          final byteOff = rec.dataOffset + i * 2;
          if (byteOff + 1 >= data.length) break;
          final ch = (data[byteOff + 1] << 8) | data[byteOff];
          sb.writeCharCode(ch == 0x0D ? 0x0A : ch);
        }
        texts.add(sb.toString());
      } else if (rec.recType == PPTRecordType.textBytes && rec.recLen > 0) {
        final sb = StringBuffer();
        for (var i = 0; i < rec.recLen; i++) {
          final byteOff = rec.dataOffset + i;
          if (byteOff >= data.length) break;
          final ch = data[byteOff];
          sb.writeCharCode(ch == 0x0D ? 0x0A : ch);
        }
        texts.add(sb.toString());
      }

      offset = nextOffset;
    }

    return texts;
  }
}

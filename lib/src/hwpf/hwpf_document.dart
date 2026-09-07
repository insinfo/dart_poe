// Port of org.apache.poi.hwpf.HWPFDocument
// Word 97-2003 (.doc) binary format reader via OLE2/POIFS
library;

import 'dart:typed_data';

import '../poifs/filesystem/poifs_file_system.dart';
import '../poifs/property/property.dart';
import '../common/io/little_endian.dart';

/// File Information Block (FIB) — essential header of a Word .doc file.
/// Located at the start of the "WordDocument" stream.
class FIB {
  final int wIdent; // 0x00: magic number (must be 0xA5EC)
  final int nFib; // 0x02: FIB version
  final int lid; // 0x06: language id
  final int pnNext; // 0x08: next page number
  final int flags; // 0x0A: flags (fDot, fGlsy, etc.)
  final int nFibBack; // 0x0C: backward-compatible FIB version
  final int fcClx; // offset to CLX (complex file table) in Table stream
  final int lcbClx; // size of CLX
  final int ccpText; // char count of main document text
  final int ccpFtn; // char count of footnotes
  final int ccpHdr; // char count of headers
  final int ccpAtn; // char count of annotations

  FIB({
    required this.wIdent,
    required this.nFib,
    required this.lid,
    required this.pnNext,
    required this.flags,
    required this.nFibBack,
    required this.fcClx,
    required this.lcbClx,
    required this.ccpText,
    required this.ccpFtn,
    required this.ccpHdr,
    required this.ccpAtn,
  });

  bool get isValid => wIdent == 0xA5EC;
  bool get isDot => (flags & 0x0001) != 0;
  bool get isComplex => (flags & 0x0004) != 0;
  bool get isEncrypted => (flags & 0x0100) != 0;

  factory FIB.parse(Uint8List data) {
    final wIdent = LittleEndian.getUShort(data, 0x00);
    final nFib = LittleEndian.getUShort(data, 0x02);
    final lid = LittleEndian.getUShort(data, 0x06);
    final pnNext = LittleEndian.getUShort(data, 0x08);
    final flags = LittleEndian.getUShort(data, 0x0A);
    final nFibBack = LittleEndian.getUShort(data, 0x0C);

    // Character counts start at offset 0x004C in FibRgLw97
    var ccpText = 0;
    var ccpFtn = 0;
    var ccpHdr = 0;
    var ccpAtn = 0;
    if (data.length >= 0x60) {
      ccpText = LittleEndian.getInt(data, 0x4C);
      ccpFtn = LittleEndian.getInt(data, 0x50);
      ccpHdr = LittleEndian.getInt(data, 0x54);
      ccpAtn = LittleEndian.getInt(data, 0x5C);
    }

    // CLX offset in FibRgFcLcb97 — fcClx at offset 0x01A2, lcbClx at 0x01A6
    var fcClx = 0;
    var lcbClx = 0;
    if (data.length >= 0x01AA) {
      fcClx = LittleEndian.getInt(data, 0x01A2);
      lcbClx = LittleEndian.getInt(data, 0x01A6);
    }

    return FIB(
      wIdent: wIdent,
      nFib: nFib,
      lid: lid,
      pnNext: pnNext,
      flags: flags,
      nFibBack: nFibBack,
      fcClx: fcClx,
      lcbClx: lcbClx,
      ccpText: ccpText,
      ccpFtn: ccpFtn,
      ccpHdr: ccpHdr,
      ccpAtn: ccpAtn,
    );
  }
}

/// A text piece from the CLX (complex file table) piece table.
class TextPiece {
  final int start; // character position start
  final int end; // character position end
  final int fcStart; // file offset in WordDocument stream
  final bool isUnicode;

  TextPiece({
    required this.start,
    required this.end,
    required this.fcStart,
    required this.isUnicode,
  });

  int get charCount => end - start;
}

/// Represents a paragraph in a Word .doc document.
class HWPFParagraph {
  final String text;

  HWPFParagraph(this.text);

  @override
  String toString() => text;
}

/// Word .doc binary document reader.
/// Reads OLE2 containers with "WordDocument" and "0Table"/"1Table" streams,
/// parses the FIB (File Information Block), CLX piece table, and extracts text.
class HWPFDocument {
  final POIFSFileSystem _fs;
  late final FIB fib;
  late final List<TextPiece> _textPieces;
  late final String _text;
  late final List<HWPFParagraph> _paragraphs;

  HWPFDocument._(this._fs) {
    _parse();
  }

  factory HWPFDocument.fromBytes(Uint8List bytes) {
    final fs = POIFSFileSystem.open(bytes);
    return HWPFDocument._(fs);
  }

  factory HWPFDocument.fromFileSystem(POIFSFileSystem fs) {
    return HWPFDocument._(fs);
  }

  /// Full extracted text of the document.
  String get text => _text;

  /// Paragraphs (split by paragraph marks).
  List<HWPFParagraph> get paragraphs => List.unmodifiable(_paragraphs);

  /// Number of paragraphs.
  int get paragraphCount => _paragraphs.length;

  void _parse() {
    // 1. Read WordDocument stream
    final wordDocData = _findStream('WordDocument');
    if (wordDocData == null) {
      throw FormatException('Stream "WordDocument" not found in OLE2 container.');
    }

    // 2. Parse FIB
    fib = FIB.parse(wordDocData);
    if (!fib.isValid) {
      throw FormatException(
          'Invalid Word document: FIB magic is 0x${fib.wIdent.toRadixString(16)}, expected 0xA5EC.');
    }
    if (fib.isEncrypted) {
      throw UnsupportedError('Encrypted Word .doc files are not supported yet.');
    }

    // 3. Read the Table stream (0Table or 1Table)
    final whichTable = (fib.flags & 0x0200) != 0 ? '1Table' : '0Table';
    final tableData = _findStream(whichTable);
    if (tableData == null) {
      throw FormatException('Table stream "$whichTable" not found.');
    }

    // 4. Parse CLX piece table from Table stream
    _textPieces = _parseClx(tableData, fib.fcClx, fib.lcbClx);

    // 5. Extract text from WordDocument stream using piece table
    _text = _extractText(wordDocData, _textPieces);

    // 6. Split into paragraphs
    _paragraphs = _splitParagraphs(_text);
  }

  Uint8List? _findStream(String name) {
    for (final prop in _fs.root.children) {
      if (prop is DocumentProperty && prop.name == name) {
        return _fs.getPropertyData(prop);
      }
    }
    return null;
  }

  /// Parse the CLX structure to extract the piece table.
  /// CLX = array of Prc (optional) followed by Pcdt.
  /// Pcdt starts with byte 0x02, then lcb (int32), then PLC.
  List<TextPiece> _parseClx(Uint8List tableData, int fcClx, int lcbClx) {
    if (fcClx <= 0 || lcbClx <= 0 || fcClx + lcbClx > tableData.length) {
      // No CLX — the document may be a simple (non-complex) file.
      // For simple files, text is stored directly starting at 0x0200 in WordDocument.
      return [
        TextPiece(
          start: 0,
          end: fib.ccpText,
          fcStart: 0x0200, // default text start for simple documents
          isUnicode: false,
        ),
      ];
    }

    var offset = fcClx;
    final end = fcClx + lcbClx;

    // Skip Prc entries (identified by byte 0x01)
    while (offset < end && tableData[offset] == 0x01) {
      // Prc: 1 byte clxt + 2 bytes cbGrpprl + grpprl
      final cbGrpprl = LittleEndian.getUShort(tableData, offset + 1);
      offset += 3 + cbGrpprl;
    }

    // Pcdt must start with 0x02
    if (offset >= end || tableData[offset] != 0x02) {
      return [
        TextPiece(
          start: 0,
          end: fib.ccpText,
          fcStart: 0x0200,
          isUnicode: false,
        ),
      ];
    }
    offset++; // skip 0x02

    final lcbPcdt = LittleEndian.getInt(tableData, offset);
    offset += 4;

    // PLC of piece descriptors
    // n+1 CPs followed by n PDs (each PD is 8 bytes)
    final plcStart = offset;

    // Calculate number of pieces: lcb = (n+1)*4 + n*8 => lcb = 4 + 12n => n = (lcb-4)/12
    final n = (lcbPcdt - 4) ~/ 12;

    final pieces = <TextPiece>[];
    for (var i = 0; i < n; i++) {
      final cpStart = LittleEndian.getInt(tableData, plcStart + i * 4);
      final cpEnd = LittleEndian.getInt(tableData, plcStart + (i + 1) * 4);

      // Piece Descriptor is 8 bytes starting after the (n+1) CPs
      final pdOffset = plcStart + (n + 1) * 4 + i * 8;
      // wFlags at pd+0 (2 bytes), fc at pd+2 (4 bytes)
      final fc = LittleEndian.getInt(tableData, pdOffset + 2);

      // If bit 30 (0x40000000) of fc is set, text is ANSI (compressed);
      // otherwise Unicode. The actual file offset is fc & ~0x40000000,
      // and for ANSI text, divide by 2 to get byte offset.
      final isAnsi = (fc & 0x40000000) != 0;
      final actualFc = fc & ~0x40000000;

      pieces.add(TextPiece(
        start: cpStart,
        end: cpEnd,
        fcStart: isAnsi ? (actualFc ~/ 2) : actualFc,
        isUnicode: !isAnsi,
      ));
    }

    return pieces;
  }

  String _extractText(Uint8List wordDocData, List<TextPiece> pieces) {
    final sb = StringBuffer();

    for (final piece in pieces) {
      final charCount = piece.charCount;
      if (charCount <= 0) continue;

      if (piece.isUnicode) {
        // Each character is 2 bytes (UTF-16LE)
        final byteCount = charCount * 2;
        if (piece.fcStart + byteCount > wordDocData.length) continue;
        for (var i = 0; i < charCount; i++) {
          final offset = piece.fcStart + i * 2;
          final ch = (wordDocData[offset + 1] << 8) | wordDocData[offset];
          sb.writeCharCode(ch);
        }
      } else {
        // ANSI: 1 byte per character
        if (piece.fcStart + charCount > wordDocData.length) continue;
        for (var i = 0; i < charCount; i++) {
          sb.writeCharCode(wordDocData[piece.fcStart + i]);
        }
      }
    }

    // Trim to ccpText characters (main document body only)
    final fullText = sb.toString();
    if (fullText.length > fib.ccpText && fib.ccpText > 0) {
      return fullText.substring(0, fib.ccpText);
    }
    return fullText;
  }

  List<HWPFParagraph> _splitParagraphs(String text) {
    // Word uses \r (0x0D) as paragraph separator
    final parts = text.split('\r');
    return parts
        .where((p) => p.isNotEmpty)
        .map((p) => HWPFParagraph(p.replaceAll('\x07', '')))
        .toList();
  }
}

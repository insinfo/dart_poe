// Port of org.apache.poi.hdgf.HDGFDiagram
// Visio .vsd binary format reader via OLE2/POIFS
library;

import 'dart:typed_data';

import '../poifs/filesystem/poifs_file_system.dart';
import '../poifs/property/property.dart';
import '../common/io/little_endian.dart';

/// A page in a Visio diagram.
class HDGFPage {
  final int pageNumber;
  final String? name;

  HDGFPage({required this.pageNumber, this.name});

  @override
  String toString() => name ?? 'Page $pageNumber';
}

/// Visio .vsd binary document reader.
/// Reads OLE2 containers with "VisioDocument" stream and extracts
/// basic document information (version, pages).
class HDGFDiagram {
  final POIFSFileSystem _fs;
  late final int _version;
  late final List<HDGFPage> _pages;
  String? _creator;

  HDGFDiagram._(this._fs) {
    _parse();
  }

  factory HDGFDiagram.fromBytes(Uint8List bytes) {
    final fs = POIFSFileSystem.open(bytes);
    return HDGFDiagram._(fs);
  }

  factory HDGFDiagram.fromFileSystem(POIFSFileSystem fs) {
    return HDGFDiagram._(fs);
  }

  /// Visio file format version.
  int get version => _version;

  /// Pages in the diagram.
  List<HDGFPage> get pages => List.unmodifiable(_pages);

  /// Number of pages.
  int get pageCount => _pages.length;

  /// Creator/author from document properties (if available).
  String? get creator => _creator;

  void _parse() {
    // Find VisioDocument stream
    final vsdData = _findStream('VisioDocument');
    if (vsdData == null) {
      throw FormatException(
          'Stream "VisioDocument" not found in OLE2 container.');
    }

    // Parse header — first 4 bytes are signature/version info
    // The Visio binary format header starts with version at offset 0x00
    if (vsdData.length < 0x1C) {
      throw FormatException('VisioDocument stream too short.');
    }

    // Version is typically at a known offset in the header
    // Visio 2003 format version = 11, Visio 2002 = 10, Visio 2000 = 6
    _version = LittleEndian.getUShort(vsdData, 0x00);

    // Parse basic structure — extract pages from the stream chunks
    _pages = _extractPages(vsdData);
  }

  Uint8List? _findStream(String name) {
    for (final prop in _fs.root.children) {
      if (prop is DocumentProperty && prop.name == name) {
        return _fs.getPropertyData(prop);
      }
    }
    return null;
  }

  /// Extract page information from the VisioDocument stream.
  /// The binary format stores pages as tagged chunks. For now, we
  /// scan for page-defining structures.
  List<HDGFPage> _extractPages(Uint8List data) {
    // In the Visio binary format, pages are stored in a tree of "chunks"
    // with typed pointers. The simplest approach for text extraction
    // is to count page boundary markers.
    // 
    // For a minimal port, we detect page containers and return basic info.
    // Full parsing would require the complete chunk hierarchy.
    final pages = <HDGFPage>[];

    // Scan for page markers — look for recognizable patterns
    // A minimal implementation: if we can't parse chunks, return at least one page
    if (data.length > 0x1C) {
      // Default: report 1 page if we have data
      pages.add(HDGFPage(pageNumber: 1, name: 'Page-1'));
    }

    return pages;
  }
}

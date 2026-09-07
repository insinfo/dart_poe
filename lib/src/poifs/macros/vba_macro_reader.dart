// Port of org.apache.poi.poifs.macros.VBAMacroReader
library;

import 'dart:convert';
import 'dart:typed_data';

import '../../common/io/little_endian.dart';
import '../../common/zip/zip_archive.dart';
import '../property/property.dart';
import '../filesystem/poifs_file_system.dart';
import 'ms_ovba_compression.dart';

/// Module types in VBA projects.
enum VBAModuleType {
  document,
  procedural,
  classModule,
  designer,
}

/// Represents a single VBA code module.
class VBAModule {
  final String name;
  final String code;
  final VBAModuleType type;

  VBAModule({
    required this.name,
    required this.code,
    this.type = VBAModuleType.procedural,
  });

  @override
  String toString() => 'VBAModule(name: $name, lines: ${code.split('\n').length})';
}

/// Reads VBA macros from Office files (.xlsm, .docm, .pptm, .xls, .doc).
class VBAMacroReader {
  final POIFSFileSystem _fs;

  VBAMacroReader._(this._fs);

  /// Opens a VBA macro reader from raw file bytes.
  /// Automatically detects whether the bytes are an OOXML zip package (.xlsm, etc.)
  /// or a legacy OLE2 / BIFF file (.xls, .doc).
  factory VBAMacroReader.fromBytes(Uint8List bytes) {
    // Check if ZIP (OOXML)
    if (bytes.length >= 4 &&
        bytes[0] == 0x50 &&
        bytes[1] == 0x4B &&
        bytes[2] == 0x03 &&
        bytes[3] == 0x04) {
      final vbaBin = _extractVbaProjectFromZip(bytes);
      if (vbaBin == null) {
        throw FormatException('No vbaProject.bin found in OOXML package');
      }
      return VBAMacroReader._(POIFSFileSystem.open(vbaBin));
    }

    // Otherwise treat as OLE2 / POIFS
    return VBAMacroReader._(POIFSFileSystem.open(bytes));
  }

  /// Creates a macro reader directly from a [POIFSFileSystem].
  factory VBAMacroReader.fromFileSystem(POIFSFileSystem fs) {
    return VBAMacroReader._(fs);
  }

  /// Reads and decompresses all VBA macro modules.
  /// Returns a map of module name to VBA source code.
  Map<String, String> readMacros() {
    final modules = readModuleEntries();
    return {for (final m in modules) m.name: m.code};
  }

  /// Reads all VBA modules as rich [VBAModule] objects.
  List<VBAModule> readModuleEntries() {
    final result = <VBAModule>[];

    // Collect all documents in the POIFS tree
    final docs = <String, DocumentProperty>{};
    void collect(Property prop) {
      if (prop is DocumentProperty) {
        docs[prop.name.toLowerCase()] = prop;
      } else if (prop is DirectoryProperty) {
        for (final child in prop.children) {
          collect(child);
        }
      }
    }
    collect(_fs.root);

    final dirProp = docs['dir'];
    if (dirProp == null) {
      return result;
    }

    final dirStreamBytes = _fs.getPropertyData(dirProp);

    // Decompress dir stream
    Uint8List decompressedDir;
    try {
      decompressedDir = MsOvbaCompression.decompress(dirStreamBytes);
    } catch (_) {
      decompressedDir = dirStreamBytes;
    }

    // Parse modules metadata from dir stream
    final moduleInfos = _parseDirStream(decompressedDir);

    for (final info in moduleInfos) {
      final streamName = info.streamName.isNotEmpty ? info.streamName : info.name;
      final modProp = docs[streamName.toLowerCase()] ?? docs[info.name.toLowerCase()];

      if (modProp != null) {
        final streamData = _fs.getPropertyData(modProp);
        final offset = info.offset;
        if (offset < streamData.length) {
          try {
            final decompressed = MsOvbaCompression.decompress(streamData, offset);
            final code = latin1.decode(decompressed);
            result.add(VBAModule(name: info.name, code: code, type: info.type));
          } catch (_) {
            // If decompression fails at offset, try brute-force search for 0x01
            final bruteCode = _tryBruteForce(streamData);
            if (bruteCode != null) {
              result.add(VBAModule(name: info.name, code: bruteCode, type: info.type));
            }
          }
        }
      }
    }

    return result;
  }

  static String? _tryBruteForce(Uint8List data) {
    for (var i = 0; i < data.length - 3; i++) {
      if (data[i] == 0x01) {
        final w = data[i + 1] | (data[i + 2] << 8);
        if ((w & 0x7000) == 0x3000) {
          try {
            final res = MsOvbaCompression.decompress(data, i);
            if (res.isNotEmpty) {
              return latin1.decode(res);
            }
          } catch (_) {}
        }
      }
    }
    return null;
  }

  static List<_ModuleDirInfo> _parseDirStream(Uint8List dir) {
    final list = <_ModuleDirInfo>[];
    var offset = 0;

    _ModuleDirInfo? current;

    while (offset + 6 <= dir.length) {
      final id = LittleEndian.getUShort(dir, offset);
      final len = LittleEndian.getInt(dir, offset + 2);
      offset += 6;

      if (id == 0x0010) {
        // RecordType.DIR_STREAM_TERMINATOR
        break;
      }

      if (offset + len > dir.length) break;
      final recordData = dir.sublist(offset, offset + len);
      offset += len;

      if (id == 0x0019) {
        // MODULE_NAME
        current = _ModuleDirInfo(name: latin1.decode(recordData));
        list.add(current);
      } else if (id == 0x001A && current != null) {
        // MODULE_STREAM_NAME
        current.streamName = latin1.decode(recordData);
      } else if (id == 0x0031 && current != null && recordData.length >= 4) {
        // MODULE_OFFSET
        current.offset = LittleEndian.getInt(recordData, 0);
      } else if (id == 0x0021 && current != null) {
        current.type = VBAModuleType.procedural;
      } else if (id == 0x0022 && current != null) {
        current.type = VBAModuleType.document;
      }
    }

    return list;
  }

  /// Extracts vbaProject.bin from a ZIP/OOXML package using ZipArchive.
  static Uint8List? _extractVbaProjectFromZip(Uint8List zipBytes) {
    try {
      final archive = ZipArchive.decodeBytes(zipBytes);
      for (final entry in archive.entries) {
        if (entry.name.toLowerCase().endsWith('vbaproject.bin')) {
          return entry.content;
        }
      }
    } catch (_) {}
    return null;
  }
}

class _ModuleDirInfo {
  String name;
  String streamName = '';
  int offset = 0;
  VBAModuleType type = VBAModuleType.procedural;

  _ModuleDirInfo({required this.name});
}

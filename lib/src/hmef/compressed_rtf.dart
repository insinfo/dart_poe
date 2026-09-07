// Port of org.apache.poi.hmef.CompressedRTF and org.apache.poi.util.LZWDecompresser
library;

import 'dart:convert';
import 'dart:typed_data';

/// Handles decompression of LZW-compressed RTF used in TNEF (`winmail.dat`)
/// and Outlook MAPI messages ([MS-OXRTFCP]).
class CompressedRTF {
  /// Signature for compressed RTF ('LZFu' in Little Endian).
  static const int compressedSignature = 0x75465A4C;

  /// Signature for uncompressed RTF ('MELA' in Little Endian).
  static const int uncompressedSignature = 0x414C454D;

  /// The 4096-byte LZW dictionary is pre-loaded with standard RTF fragments.
  static const String lzwRtfPreload =
      r'{\rtf1\ansi\mac\deff0\deftab720{\fonttbl;}{\f0\fnil \froman \fswiss '
      r'\fmodern \fscript \fdecor MS Sans SerifSymbolArialTimes New RomanCourier'
      '{\\colortbl\\red0\\green0\\blue0\n\r\\par \\pard\\plain\\f0\\fs20\\b\\i\\u\\tab\\tx';

  static const int dictSize = 4096;
  static const int dictMask = 4095;

  /// Decompresses the compressed RTF byte stream.
  Uint8List decompress(Uint8List src) {
    if (src.length < 16) {
      throw FormatException('Compressed RTF stream too short (${src.length} bytes)');
    }

    final bd = ByteData.sublistView(src);
    final compressedSize = bd.getUint32(0, Endian.little);
    final decompressedSize = bd.getUint32(4, Endian.little);
    final signature = bd.getUint32(8, Endian.little);
    // uint32 at 12 is CRC

    if (signature == uncompressedSignature) {
      final copyLen = decompressedSize < (src.length - 16) ? decompressedSize : (src.length - 16);
      return Uint8List.fromList(src.sublist(16, 16 + copyLen));
    }

    if (signature != compressedSignature) {
      throw FormatException('Invalid RTF compression signature: 0x${signature.toRadixString(16)}');
    }

    // Initialize 4096-byte dictionary pre-filled with RTF preload
    final dict = Uint8List(dictSize);
    final preloadBytes = ascii.encode(lzwRtfPreload);
    dict.setRange(0, preloadBytes.length, preloadBytes);
    var writePos = preloadBytes.length;

    final output = BytesBuilder(copy: false);
    var srcOffset = 16;
    final srcLimit = (compressedSize + 4) < src.length ? (compressedSize + 4) : src.length;

    while (srcOffset < srcLimit && output.length < decompressedSize) {
      final flagByte = src[srcOffset++];
      for (var mask = 1; mask < 256; mask <<= 1) {
        if (output.length >= decompressedSize || srcOffset >= srcLimit) break;

        final isCompressed = (flagByte & mask) != 0;
        if (!isCompressed) {
          // Literal uncompressed byte
          final b = src[srcOffset++];
          dict[writePos & dictMask] = b;
          writePos++;
          output.addByte(b);
        } else {
          // Compressed reference: 2 bytes
          if (srcOffset + 1 >= srcLimit) break;
          final pt1 = src[srcOffset++];
          final pt2 = src[srcOffset++];

          final length = (pt2 & 0x0F) + 2;
          final refPos = (pt1 << 4) | (pt2 >> 4);

          for (var i = 0; i < length; i++) {
            if (output.length >= decompressedSize) break;
            final b = dict[(refPos + i) & dictMask];
            dict[(writePos + i) & dictMask] = b;
            output.addByte(b);
          }
          writePos += length;
        }
      }
    }

    return output.toBytes();
  }

  /// Helper to decompress and decode to a UTF-8/ANSI string.
  String decompressToString(Uint8List src) {
    final bytes = decompress(src);
    return latin1.decode(bytes);
  }
}

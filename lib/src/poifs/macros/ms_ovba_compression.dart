// Port of org.apache.poi.util.RLEDecompressingInputStream (MS-OVBA decompression)
library;

import 'dart:typed_data';

/// Implements MS-OVBA Run Length Encoding (RLE) decompression.
/// See: [MS-OVBA] 2.4.1.1.5 Compression and Decompression.
class MsOvbaCompression {
  MsOvbaCompression._();

  static const List<int> _power2 = [
    0x0001, 0x0002, 0x0004, 0x0008,
    0x0010, 0x0020, 0x0040, 0x0080,
    0x0100, 0x0200, 0x0400, 0x0800,
    0x1000, 0x2000, 0x4000, 0x8000,
  ];

  /// Decompresses an MS-OVBA compressed byte array.
  static Uint8List decompress(Uint8List src, [int offset = 0]) {
    if (offset >= src.length) {
      return Uint8List(0);
    }

    final header = src[offset++];
    if (header != 0x01) {
      throw FormatException('MS-OVBA header byte 0x01 expected, received 0x${header.toRadixString(16)}');
    }

    final outBuf = <int>[];

    while (offset + 2 <= src.length) {
      final w = src[offset] | (src[offset + 1] << 8);
      offset += 2;

      if (w == 0) break;

      final chunkSize = (w & 0x0FFF) + 1;
      final rawChunk = (w & 0x8000) == 0;

      if (rawChunk) {
        if (offset + chunkSize > src.length) {
          throw FormatException('Truncated raw chunk in MS-OVBA stream');
        }
        outBuf.addAll(src.sublist(offset, offset + chunkSize));
        offset += chunkSize;
      } else {
        // Compressed chunk
        var inChunk = 0;
        final chunkOutStart = outBuf.length;

        while (inChunk < chunkSize && offset < src.length) {
          final tokenFlags = src[offset++];
          inChunk++;

          for (var n = 0; n < 8; n++) {
            if (inChunk >= chunkSize || offset >= src.length) break;

            if ((tokenFlags & _power2[n]) == 0) {
              // Literal byte
              outBuf.add(src[offset++]);
              inChunk++;
            } else {
              // CopyToken (2 bytes)
              if (offset + 2 > src.length) break;
              final token = src[offset] | (src[offset + 1] << 8);
              offset += 2;
              inChunk += 2;

              final currentOffsetInChunk = outBuf.length - chunkOutStart;
              final copyLenBits = _getCopyLenBits(currentOffsetInChunk - 1);
              final copyOffset = (token >> copyLenBits) + 1;
              final copyLen = (token & (_power2[copyLenBits] - 1)) + 3;

              final startPos = outBuf.length - copyOffset;
              for (var i = 0; i < copyLen; i++) {
                if (startPos + i >= 0 && startPos + i < outBuf.length) {
                  outBuf.add(outBuf[startPos + i]);
                } else {
                  outBuf.add(0);
                }
              }
            }
          }
        }
      }
    }

    return Uint8List.fromList(outBuf);
  }

  /// Helper to calculate how many bits in CopyToken are used for CopyLength.
  static int _getCopyLenBits(int offset) {
    for (var n = 11; n >= 4; n--) {
      if ((offset & _power2[n]) != 0) {
        return 15 - n;
      }
    }
    return 12;
  }

  /// Compresses a raw byte stream into MS-OVBA format (using raw chunks or simple compression).
  static Uint8List compress(Uint8List data) {
    final builder = BytesBuilder();
    builder.addByte(0x01); // Header byte

    var offset = 0;
    while (offset < data.length) {
      final chunkLen = (data.length - offset) < 4096 ? (data.length - offset) : 4096;
      // Header for raw chunk: (0x3000 | (chunkLen - 1))
      final header = 0x3000 | (chunkLen - 1);
      builder.addByte(header & 0xFF);
      builder.addByte((header >> 8) & 0xFF);
      builder.add(data.sublist(offset, offset + chunkLen));
      offset += chunkLen;
    }

    return builder.toBytes();
  }
}

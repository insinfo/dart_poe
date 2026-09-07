// Tests for HSLF (PowerPoint .ppt) binary presentation reader
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

/// Build a minimal synthetic .ppt OLE2 file with a "PowerPoint Document" stream
/// containing SlideListWithText with TextBytesAtom records.
Uint8List _buildSyntheticPpt(List<List<String>> slidesTexts) {
  final bb = BytesBuilder(copy: false);

  // Document container (recVer=0x0F, recInstance=0, recType=1000)
  // We'll build the content first, then wrap with header
  final contentBuilder = BytesBuilder(copy: false);

  // SlideListWithText container (recVer=0x0F, recInstance=0, recType=4080)
  final sltBuilder = BytesBuilder(copy: false);

  for (var slideIdx = 0; slideIdx < slidesTexts.length; slideIdx++) {
    final texts = slidesTexts[slideIdx];

    // SlidePersistAtom (recVer=0x00, recInstance=0, recType=1011, recLen=20)
    _writeRecordHeader(sltBuilder, 0x00, 0, PPTRecordType.slidePersistAtom, 20);
    final spaBuf = Uint8List(20);
    // slideId
    spaBuf[0] = slideIdx + 1;
    sltBuilder.add(spaBuf);

    for (final text in texts) {
      // TextHeaderAtom (recVer=0x00, recInstance=0, recType=3999, recLen=4)
      _writeRecordHeader(sltBuilder, 0x00, 0, PPTRecordType.textHeader, 4);
      sltBuilder.add(Uint8List(4)); // text type = 0 (title)

      // TextBytesAtom (ANSI text)
      final textBytes = Uint8List.fromList(text.codeUnits.map((c) => c & 0xFF).toList());
      _writeRecordHeader(sltBuilder, 0x00, 0, PPTRecordType.textBytes, textBytes.length);
      sltBuilder.add(textBytes);
    }
  }

  final sltContent = sltBuilder.toBytes();
  _writeRecordHeader(contentBuilder, 0x0F, 0, PPTRecordType.slideListWithText, sltContent.length);
  contentBuilder.add(sltContent);

  // EndDocumentAtom
  _writeRecordHeader(contentBuilder, 0x00, 0, PPTRecordType.endDocument, 0);

  final docContent = contentBuilder.toBytes();
  _writeRecordHeader(bb, 0x0F, 0, PPTRecordType.document, docContent.length);
  bb.add(docContent);

  final pptStreamData = bb.toBytes();

  // Create OLE2 package
  return POIFSFileSystem.createPackage({
    'PowerPoint Document': Uint8List.fromList(pptStreamData),
  });
}

void _writeRecordHeader(BytesBuilder bb, int recVer, int recInstance, int recType, int recLen) {
  final header = Uint8List(8);
  final verInst = (recInstance << 4) | (recVer & 0x0F);
  header[0] = verInst & 0xFF;
  header[1] = (verInst >> 8) & 0xFF;
  header[2] = recType & 0xFF;
  header[3] = (recType >> 8) & 0xFF;
  header[4] = recLen & 0xFF;
  header[5] = (recLen >> 8) & 0xFF;
  header[6] = (recLen >> 16) & 0xFF;
  header[7] = (recLen >> 24) & 0xFF;
  bb.add(header);
}

void main() {
  group('HSLFSlideShow (PowerPoint .ppt)', () {
    test('leitura de slides com texto ANSI', () {
      final pptBytes = _buildSyntheticPpt([
        ['Titulo Slide 1', 'Corpo do slide 1'],
        ['Titulo Slide 2'],
      ]);

      expect(FileMagic.valueOf(pptBytes), equals(FileMagic.ole2));

      final ppt = HSLFSlideShow.fromBytes(pptBytes);
      expect(ppt.slideCount, equals(2));
      expect(ppt.slides[0].textRuns, contains('Titulo Slide 1'));
      expect(ppt.slides[0].textRuns, contains('Corpo do slide 1'));
      expect(ppt.slides[1].textRuns, contains('Titulo Slide 2'));
    });

    test('slide sem texto retorna lista vazia', () {
      final pptBytes = _buildSyntheticPpt([[]]);

      final ppt = HSLFSlideShow.fromBytes(pptBytes);
      // May have 0 or 1 slide depending on whether empty slide is detected
      // Either way, no text should be found
      for (final slide in ppt.slides) {
        expect(slide.text, isEmpty);
      }
    });

    test('exceção para stream inexistente', () {
      final badBytes = POIFSFileSystem.createPackage({
        'SomeOtherStream': Uint8List(100),
      });
      expect(
        () => HSLFSlideShow.fromBytes(badBytes),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

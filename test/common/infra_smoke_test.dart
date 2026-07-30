// Testes de fumaca da infra colhida (Fase 8.0): ZIP round-trip, XML
// parse+serialize, LittleEndian e TempStore.
import 'dart:convert';
import 'dart:typed_data';

import 'package:poe/src/common/io/little_endian.dart';
import 'package:poe/src/common/store/temp_store.dart';
import 'package:poe/src/common/xml/dom.dart';
import 'package:poe/src/common/zip/zip_archive.dart';
import 'package:test/test.dart';

void main() {
  group('ZIP', () {
    test('setFile -> encode -> decode round-trip', () {
      final zip = ZipArchive();
      final payload = utf8.encode('conteudo de teste com repeticao ' * 40);
      zip.setFile('xl/test.xml', payload);
      zip.setFile('[Content_Types].xml', utf8.encode('<Types/>'));

      final bytes = zip.encode();
      final back = ZipArchive.decodeBytes(bytes);

      expect(back.entryNames, containsAll(['xl/test.xml', '[Content_Types].xml']));
      expect(back.readBytes('xl/test.xml'), equals(payload));
      expect(back.readString('[Content_Types].xml'), equals('<Types/>'));
    });

    test('deflate reduz payload compressivel', () {
      final zip = ZipArchive();
      zip.setFile('a.txt', utf8.encode('A' * 5000));
      final bytes = zip.encode();
      expect(bytes.length, lessThan(2000));
      expect(ZipArchive.decodeBytes(bytes).readBytes('a.txt')!.length, 5000);
    });
  });

  group('XML', () {
    test('parse + navegacao + serialize', () {
      const src =
          '<?xml version="1.0" encoding="UTF-8"?>'
          '<root xmlns:r="urn:x"><c r="B2" t="s"><v>0</v></c>'
          '<c r="C2"><v>3.14</v></c></root>';
      final doc = XmlDocument.parse(src);
      final root = doc.rootElement;
      expect(root.qname, 'root');
      final cells = root.childrenNamed('c').toList();
      expect(cells.length, 2);
      expect(cells[0].getAttribute('r'), 'B2');
      expect(cells[0].getAttribute('t'), 's');
      expect(cells[0].firstChild('v')!.text, '0');
      expect(cells[1].firstChild('v')!.text, '3.14');

      // round-trip preserva estrutura
      final again = XmlDocument.parse(root.toXmlString());
      expect(again.rootElement.childrenNamed('c').length, 2);
    });

    test('escaping de texto e atributo', () {
      final el = XmlElement('a');
      el.setAttribute('v', 'x & y < z "q"');
      el.add(XmlText('1 < 2 & 3'));
      final s = el.toXmlString();
      expect(s, contains('&amp;'));
      expect(s, contains('&lt;'));
      final back = XmlDocument.parse('<r>$s</r>').rootElement.firstChild('a')!;
      expect(back.getAttribute('v'), 'x & y < z "q"');
      expect(back.text, '1 < 2 & 3');
    });
  });

  group('LittleEndian', () {
    test('round-trip de tipos', () {
      final b = Uint8List(8);
      LittleEndian.putUShort(b, 0, 0xABCD);
      expect(LittleEndian.getUShort(b, 0), 0xABCD);
      LittleEndian.putInt(b, 0, -123456);
      expect(LittleEndian.getInt(b, 0), -123456);
      LittleEndian.putDouble(b, 0, 3.14159);
      expect(LittleEndian.getDouble(b, 0), closeTo(3.14159, 1e-12));
    });
  });

  group('TempStore', () {
    test('escreve e le blob', () async {
      final store = createTempStore();
      final sink = store.openSink('s1');
      sink.add(utf8.encode('linha1\n'));
      sink.add(utf8.encode('linha2\n'));
      await sink.close();

      final src = store.openSource('s1');
      final bytes = await src.readAll();
      expect(utf8.decode(bytes), 'linha1\nlinha2\n');
      store.dispose();
    });
  });
}

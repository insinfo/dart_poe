// Tests for HSMF (Outlook .msg) MAPIMessage
import 'dart:convert';
import 'dart:typed_data';

import 'package:poe/poe.dart';
import 'package:test/test.dart';

/// Helper to encode a string as a MAPI Unicode (__substg1.0_PPPP001F) chunk.
Uint8List _encodeUnicode(String s) {
  final bb = BytesBuilder(copy: false);
  for (final ch in s.codeUnits) {
    bb.addByte(ch & 0xFF);
    bb.addByte((ch >> 8) & 0xFF);
  }
  return bb.toBytes();
}

/// Helper to encode a string as a MAPI ANSI (__substg1.0_PPPP001E) chunk.
Uint8List _encodeAnsi(String s) {
  return Uint8List.fromList(utf8.encode(s));
}

/// Helper to build a synthetic .msg OLE2 file with sub-storages for
/// attachments and recipients. Uses POIFSFileSystem.createPackage for
/// root-level streams only, then manually constructs the full OLE2
/// with directory entries.
Uint8List _buildSyntheticMsg({
  required String subject,
  required String body,
  required String senderName,
  required String senderEmail,
  String? displayTo,
}) {
  // For a simple test without sub-storages, we can use createPackage
  // with just root-level streams (flat MSG without __recip / __attach).
  // This is sufficient to test basic MAPI property parsing.
  final streams = <String, Uint8List>{};

  // Subject (Unicode)
  streams['__substg1.0_0037001F'] = _encodeUnicode(subject);

  // Body (Unicode)
  streams['__substg1.0_1000001F'] = _encodeUnicode(body);

  // Sender Name (Unicode)
  streams['__substg1.0_0042001F'] = _encodeUnicode(senderName);

  // Sender Email (ANSI)
  streams['__substg1.0_0C1F001E'] = _encodeAnsi(senderEmail);

  if (displayTo != null) {
    streams['__substg1.0_0E04001F'] = _encodeUnicode(displayTo);
  }

  return POIFSFileSystem.createPackage(streams);
}

void main() {
  group('MAPIMessage (Outlook .msg / HSMF)', () {
    test('leitura de subject, body, sender e displayTo de MSG sintético', () {
      final msgBytes = _buildSyntheticMsg(
        subject: 'Reunião de Q4 — Resultados',
        body: 'Prezados,\nSegue a pauta da reunião trimestral.\nAtenciosamente.',
        senderName: 'Maria Silva',
        senderEmail: 'maria@empresa.com',
        displayTo: 'Equipe Financeira',
      );

      expect(FileMagic.valueOf(msgBytes), equals(FileMagic.ole2));

      final msg = MAPIMessage.fromBytes(msgBytes);

      expect(msg.subject, equals('Reunião de Q4 — Resultados'));
      expect(msg.textBody, contains('pauta da reunião trimestral'));
      expect(msg.senderName, equals('Maria Silva'));
      expect(msg.senderEmail, equals('maria@empresa.com'));
      expect(msg.displayTo, equals('Equipe Financeira'));
    });

    test('leitura de MSG com body ANSI (charset Latin1)', () {
      final streams = <String, Uint8List>{};
      streams['__substg1.0_0037001F'] = _encodeUnicode('Assunto Simples');
      // Body as ANSI (001E)
      streams['__substg1.0_1000001E'] = _encodeAnsi('Corpo do email em texto puro ASCII.');
      streams['__substg1.0_0042001F'] = _encodeUnicode('João');
      streams['__substg1.0_0C1F001F'] = _encodeUnicode('joao@teste.br');

      final msgBytes = POIFSFileSystem.createPackage(streams);
      final msg = MAPIMessage.fromBytes(msgBytes);

      expect(msg.subject, equals('Assunto Simples'));
      expect(msg.textBody, equals('Corpo do email em texto puro ASCII.'));
      expect(msg.senderName, equals('João'));
      expect(msg.senderEmail, equals('joao@teste.br'));
    });

    test('MSG sem subject nem body retorna null sem erro', () {
      final streams = <String, Uint8List>{};
      streams['__substg1.0_0042001F'] = _encodeUnicode('Remetente');

      final msgBytes = POIFSFileSystem.createPackage(streams);
      final msg = MAPIMessage.fromBytes(msgBytes);

      expect(msg.subject, isNull);
      expect(msg.textBody, isNull);
      expect(msg.htmlBody, isNull);
      expect(msg.senderName, equals('Remetente'));
      expect(msg.attachments, isEmpty);
      expect(msg.recipients, isEmpty);
    });

    test('MSG com body HTML unicode', () {
      final streams = <String, Uint8List>{};
      streams['__substg1.0_0037001F'] = _encodeUnicode('HTML Test');
      streams['__substg1.0_1013001F'] =
          _encodeUnicode('<html><body><b>Olá Mundo</b></body></html>');

      final msgBytes = POIFSFileSystem.createPackage(streams);
      final msg = MAPIMessage.fromBytes(msgBytes);

      expect(msg.subject, equals('HTML Test'));
      expect(msg.htmlBody, contains('<b>Olá Mundo</b>'));
    });
  });
}

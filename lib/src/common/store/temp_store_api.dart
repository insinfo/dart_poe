// Abstracao de armazenamento temporario para o caminho de streaming
// (docs/02-arquitetura.md §2.4, docs/07-performance.md).
//
// O nucleo opera sobre bytes em memoria; quando o streaming de escrita precisa
// derramar linhas para "disco", ele usa TempStore. A implementacao concreta e
// escolhida por conditional import: memoria (web/default) ou dart:io
// (backend/Flutter). Este arquivo e 100% puro.
library;

import 'dart:typed_data';

/// Armazenamento de blobs temporarios identificados por [id].
abstract interface class TempStore {
  /// Abre um destino de escrita sequencial para [id].
  ByteSink openSink(String id);

  /// Abre uma fonte de leitura para um [id] previamente escrito e fechado.
  ByteSource openSource(String id);

  /// Libera os recursos associados a [id].
  void release(String id);

  /// Libera tudo.
  void dispose();
}

/// Destino de escrita sequencial (append de chunks).
abstract interface class ByteSink {
  void add(List<int> bytes);
  Future<void> close();
}

/// Fonte de leitura de um blob temporario.
abstract interface class ByteSource {
  int get length;

  /// Le todo o conteudo (uso simples; o streaming real por chunks entra na
  /// Fase 6 conforme necessidade).
  Future<Uint8List> readAll();

  /// Le em chunks (para leitura de baixa memoria).
  Stream<Uint8List> read();
}

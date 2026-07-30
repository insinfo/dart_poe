// Implementacao de TempStore em memoria (web/default). Pura.
// Mantem o orcamento de janela do streaming; so nao descarrega para disco.
library;

import 'dart:async';
import 'dart:typed_data';

import 'temp_store_api.dart';

class MemoryTempStore implements TempStore {
  final Map<String, BytesBuilder> _blobs = {};

  @override
  ByteSink openSink(String id) {
    final builder = BytesBuilder(copy: false);
    _blobs[id] = builder;
    return _MemorySink(builder);
  }

  @override
  ByteSource openSource(String id) {
    final builder = _blobs[id];
    if (builder == null) {
      throw StateError('TempStore: id nao encontrado: $id');
    }
    return _MemorySource(builder.toBytes());
  }

  @override
  void release(String id) => _blobs.remove(id);

  @override
  void dispose() => _blobs.clear();
}

class _MemorySink implements ByteSink {
  final BytesBuilder _builder;
  _MemorySink(this._builder);

  @override
  void add(List<int> bytes) => _builder.add(bytes);

  @override
  Future<void> close() async {}
}

class _MemorySource implements ByteSource {
  final Uint8List _bytes;
  _MemorySource(this._bytes);

  @override
  int get length => _bytes.length;

  @override
  Future<Uint8List> readAll() async => _bytes;

  @override
  Stream<Uint8List> read() => Stream<Uint8List>.value(_bytes);
}

/// Fabrica usada pelo conditional import quando dart:io NAO esta disponivel.
TempStore createTempStoreImpl() => MemoryTempStore();

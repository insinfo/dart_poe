// Implementacao de TempStore com dart:io (backend/Flutter). ISOLADA por
// conditional import — UNICO arquivo de lib/ autorizado a importar dart:io
// (docs/02-arquitetura.md §2.3, whitelist em tools/check_purity.dart).
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'temp_store_api.dart';

class IoTempStore implements TempStore {
  final Directory _dir;
  final Map<String, File> _files = {};
  var _counter = 0;

  IoTempStore._(this._dir);

  factory IoTempStore() {
    final dir = Directory.systemTemp.createTempSync('poe_');
    return IoTempStore._(dir);
  }

  File _fileFor(String id) => _files.putIfAbsent(
      id, () => File('${_dir.path}${Platform.pathSeparator}blob_${_counter++}.tmp'));

  @override
  ByteSink openSink(String id) {
    final file = _fileFor(id);
    return _IoSink(file.openWrite());
  }

  @override
  ByteSource openSource(String id) {
    final file = _files[id];
    if (file == null || !file.existsSync()) {
      throw StateError('TempStore: id nao encontrado: $id');
    }
    return _IoSource(file);
  }

  @override
  void release(String id) {
    final file = _files.remove(id);
    if (file != null && file.existsSync()) file.deleteSync();
  }

  @override
  void dispose() {
    if (_dir.existsSync()) _dir.deleteSync(recursive: true);
    _files.clear();
  }
}

class _IoSink implements ByteSink {
  final IOSink _sink;
  _IoSink(this._sink);

  @override
  void add(List<int> bytes) => _sink.add(bytes);

  @override
  Future<void> close() => _sink.close();
}

class _IoSource implements ByteSource {
  final File _file;
  _IoSource(this._file);

  @override
  int get length => _file.lengthSync();

  @override
  Future<Uint8List> readAll() => _file.readAsBytes();

  @override
  Stream<Uint8List> read() =>
      _file.openRead().map((chunk) => chunk is Uint8List ? chunk : Uint8List.fromList(chunk));
}

/// Fabrica usada pelo conditional import quando dart:io ESTA disponivel.
TempStore createTempStoreImpl() => IoTempStore();

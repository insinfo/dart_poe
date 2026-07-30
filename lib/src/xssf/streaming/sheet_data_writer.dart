// port of org.apache.poi.xssf.streaming.SheetDataWriter (subconjunto MVP)
//
// Recebe linhas descarregadas da janela e as serializa como texto XML para um
// ByteSink do TempStore (memoria ou disco). Nunca acumula o sheetData inteiro.
library;

import 'dart:convert';

import '../../common/store/temp_store.dart';
import 'sxssf_row.dart';

class SheetDataWriter {
  final TempStore _store;
  final String _id;
  final ByteSink _sink;

  int _numRows = 0;
  int _lowestRow = 1 << 30;
  int _highestRow = -1;
  int _minCol = 1 << 30;
  int _maxCol = -1;

  // Buffer de texto agregado: evita um utf8.encode + sink.add por linha
  // (reduz drasticamente a alocacao/GC em planilhas grandes).
  final StringBuffer _pending = StringBuffer();
  static const int _flushThreshold = 64 * 1024; // caracteres

  SheetDataWriter(this._store, this._id) : _sink = _store.openSink(_id);

  int get numberOfFlushedRows => _numRows;
  int get lowestFlushedRow => _highestRow < 0 ? -1 : _lowestRow;
  int get highestFlushedRow => _highestRow;
  int get minFlushedCol => _maxCol < 0 ? -1 : _minCol;
  int get maxFlushedCol => _maxCol;

  /// Descarrega uma linha (agregada em lote; flush ao sink por limiar).
  void writeRow(SXSSFRow row) {
    row.writeTo(_pending);
    _numRows++;
    if (row.rowNum < _lowestRow) _lowestRow = row.rowNum;
    if (row.rowNum > _highestRow) _highestRow = row.rowNum;
    if (!row.isEmpty) {
      if (row.minCol < _minCol) _minCol = row.minCol;
      if (row.maxCol > _maxCol) _maxCol = row.maxCol;
    }
    if (_pending.length >= _flushThreshold) _flushPending();
  }

  void _flushPending() {
    if (_pending.isEmpty) return;
    _sink.add(utf8.encode(_pending.toString()));
    _pending.clear();
  }

  /// Fecha o sink e retorna a fonte para releitura na montagem final.
  Future<ByteSource> finish() async {
    _flushPending();
    await _sink.close();
    return _store.openSource(_id);
  }

  void release() => _store.release(_id);
}

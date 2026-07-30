// Port of org.apache.poi.poifs.filesystem.POIFSFileSystem
library;

import 'dart:typed_data';

import '../../common/io/little_endian.dart';
import '../property/property.dart';
import '../property/property_table.dart';
import '../storage/header_block.dart';
import 'document_input_stream.dart';
import 'file_magic.dart';

class POIFSFileSystem {
  final Uint8List rawData;
  late final HeaderBlock header;
  late final List<int> _fat;
  late final List<int> _miniFat;
  late final Uint8List _miniStream;
  late final PropertyTable propertyTable;

  POIFSFileSystem._(this.rawData) {
    _parse();
  }

  /// Abre um sistema de arquivos POIFS OLE2 a partir de bytes.
  factory POIFSFileSystem.open(Uint8List bytes) {
    final magic = FileMagic.valueOf(bytes);
    if (magic != FileMagic.ole2) {
      throw FormatException('Formato invalido: nao e um arquivo OLE2/POIFS ($magic).');
    }
    return POIFSFileSystem._(bytes);
  }

  void _parse() {
    header = HeaderBlock.parse(rawData);
    final sectorSize = header.bigBlockSize; // 512 ou 4096

    // 1. Reconstruir FAT
    _fat = _readFat(sectorSize);

    // 2. Reconstruir Tabela de Propriedades
    final propData = readSectorChain(header.propertyStart, sectorSize);
    propertyTable = PropertyTable.parse(propData);

    // 3. Reconstruir Mini FAT
    _miniFat = _readMiniFat(sectorSize);

    // 4. Reconstruir Mini Stream (armazenado nos setores principais ancorados pela RootProperty)
    final root = propertyTable.rootProperty;
    if (root.startBlock >= 0 && root.size > 0) {
      final fullMini = readSectorChain(root.startBlock, sectorSize);
      _miniStream = fullMini.length > root.size
          ? fullMini.sublist(0, root.size)
          : fullMini;
    } else {
      _miniStream = Uint8List(0);
    }
  }

  List<int> _readFat(int sectorSize) {
    final fat = <int>[];
    final intsPerSector = sectorSize ~/ 4;

    // Colher indices de todos os setores de FAT
    final fatSectorIndices = <int>[];
    for (final idx in header.bATArray) {
      if (idx >= 0) fatSectorIndices.add(idx);
    }

    // Se houver DIFAT (XBAT), percorrer a cadeia de setores DIFAT
    if (header.xbatCount > 0 && header.xbatStart >= 0) {
      var currDifatSector = header.xbatStart;
      while (currDifatSector >= 0 && currDifatSector < (rawData.length ~/ sectorSize)) {
        final offset = (currDifatSector + 1) * sectorSize;
        if (offset + sectorSize > rawData.length) break;
        for (var i = 0; i < intsPerSector - 1; i++) {
          final idx = LittleEndian.getInt(rawData, offset + i * 4);
          if (idx >= 0) fatSectorIndices.add(idx);
        }
        currDifatSector = LittleEndian.getInt(rawData, offset + (intsPerSector - 1) * 4);
      }
    }

    for (final fatSectorIdx in fatSectorIndices) {
      final offset = (fatSectorIdx + 1) * sectorSize;
      if (offset + sectorSize > rawData.length) break;
      for (var i = 0; i < intsPerSector; i++) {
        fat.add(LittleEndian.getInt(rawData, offset + i * 4));
      }
    }
    return fat;
  }

  List<int> _readMiniFat(int sectorSize) {
    if (header.sbatCount == 0 || header.sbatStart < 0) return const [];
    final miniFatData = readSectorChain(header.sbatStart, sectorSize);
    final count = miniFatData.length ~/ 4;
    final miniFat = <int>[];
    for (var i = 0; i < count; i++) {
      miniFat.add(LittleEndian.getInt(miniFatData, i * 4));
    }
    return miniFat;
  }

  /// Le uma cadeia inteira de setores principais (512 bytes).
  Uint8List readSectorChain(int startSector, int sectorSize) {
    if (startSector < 0) return Uint8List(0);
    final builder = BytesBuilder(copy: false);
    var curr = startSector;

    final visited = <int>{};
    while (curr >= 0 && !visited.contains(curr)) {
      visited.add(curr);
      final offset = (curr + 1) * sectorSize;
      if (offset >= rawData.length) break;
      final len = (offset + sectorSize <= rawData.length)
          ? sectorSize
          : rawData.length - offset;
      builder.add(rawData.sublist(offset, offset + len));

      if (curr >= _fat.length) break;
      final next = _fat[curr];
      // Sentinelas do CFB (ENDOFCHAIN=-2, FREESECT=-1, FATSECT=-3, DIFSECT=-4)
      // sao todos negativos; ponteiros validos sao >= 0.
      if (next < 0) break;
      curr = next;
    }
    return builder.toBytes();
  }

  /// Le uma cadeia inteira de mini setores (64 bytes).
  Uint8List readMiniSectorChain(int startMiniSector, int size) {
    if (startMiniSector < 0 || _miniStream.isEmpty) return Uint8List(0);
    const miniSectorSize = 64;
    final builder = BytesBuilder(copy: false);
    var curr = startMiniSector;

    final visited = <int>{};
    while (curr >= 0 && !visited.contains(curr)) {
      visited.add(curr);
      final offset = curr * miniSectorSize;
      if (offset >= _miniStream.length) break;
      final len = (offset + miniSectorSize <= _miniStream.length)
          ? miniSectorSize
          : _miniStream.length - offset;
      builder.add(_miniStream.sublist(offset, offset + len));

      if (curr >= _miniFat.length) break;
      final next = _miniFat[curr];
      if (next < 0) break; // sentinelas CFB sao negativos; ponteiros validos >= 0
      curr = next;
    }
    final result = builder.toBytes();
    return result.length > size ? result.sublist(0, size) : result;
  }

  RootProperty get root => propertyTable.rootProperty;

  /// Verifica se existe uma entrada com [name] no diretório raiz.
  bool hasEntry(String name) {
    return root.children.any((c) => c.name.toUpperCase() == name.toUpperCase());
  }

  /// Retorna o [DocumentProperty] com [name], ou null se ausente.
  DocumentProperty? getDocumentEntry(String name) {
    for (final child in root.children) {
      if (child is DocumentProperty && child.name.toUpperCase() == name.toUpperCase()) {
        return child;
      }
    }
    return null;
  }

  /// Cria um stream de leitura [DocumentInputStream] para o documento [name].
  DocumentInputStream createDocumentInputStream(String name) {
    final entry = getDocumentEntry(name);
    if (entry == null) {
      throw FormatException('Entrada POIFS "$name" nao encontrada no documento OLE2.');
    }

    final sectorSize = header.bigBlockSize;
    Uint8List data;
    if (entry.size < 4096) {
      data = readMiniSectorChain(entry.startBlock, entry.size);
    } else {
      final fullData = readSectorChain(entry.startBlock, sectorSize);
      data = fullData.length > entry.size ? fullData.sublist(0, entry.size) : fullData;
    }

    return DocumentInputStream(entry, data);
  }
}

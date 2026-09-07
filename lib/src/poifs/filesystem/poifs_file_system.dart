// Port of org.apache.poi.poifs.filesystem.POIFSFileSystem
library;

import 'dart:typed_data';

import '../../common/io/little_endian.dart';
import '../property/property.dart';
import '../property/property_table.dart';
import '../storage/bat_block.dart';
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

  /// Lê os dados binários brutos de uma entrada [Property].
  Uint8List getPropertyData(Property entry) {
    final sectorSize = header.bigBlockSize;
    if (entry.size < 4096) {
      return readMiniSectorChain(entry.startBlock, entry.size);
    } else {
      final fullData = readSectorChain(entry.startBlock, sectorSize);
      return fullData.length > entry.size ? fullData.sublist(0, entry.size) : fullData;
    }
  }

  /// Cria um arquivo binário OLE2/CFB a partir de um mapa de entradas {nome: bytes}.
  /// Suporta múltiplos streams com particionamento automático entre setores padrão (512B)
  /// e mini-setores (64B) para streams < 4096 bytes.
  static Uint8List createPackage(Map<String, Uint8List> streams) {
    const sectorSize = 512;
    const miniSectorSize = 64;
    const miniCutoff = 4096;

    final miniStreams = <String, Uint8List>{};
    for (final entry in streams.entries) {
      if (entry.value.length < miniCutoff && entry.value.isNotEmpty) {
        miniStreams[entry.key] = entry.value;
      }
    }

    final miniStreamBuilder = BytesBuilder(copy: false);
    final miniFatValues = <int>[];
    final miniStartBlocks = <String, int>{};

    for (final entry in miniStreams.entries) {
      final data = entry.value;
      final start = miniFatValues.length;
      miniStartBlocks[entry.key] = start;
      final numBlocks = (data.length + miniSectorSize - 1) ~/ miniSectorSize;
      for (var i = 0; i < numBlocks - 1; i++) {
        miniFatValues.add(start + i + 1);
      }
      miniFatValues.add(BATConstants.endOfChain);

      final padded = Uint8List(numBlocks * miniSectorSize);
      padded.setRange(0, data.length, data);
      miniStreamBuilder.add(padded);
    }

    final rawMiniStream = miniStreamBuilder.toBytes();
    final paddedMiniStreamLength =
        (rawMiniStream.length + sectorSize - 1) ~/ sectorSize * sectorSize;
    final miniStreamBytes = Uint8List(paddedMiniStreamLength);
    miniStreamBytes.setRange(0, rawMiniStream.length, rawMiniStream);

    final root = RootProperty(
      startBlock: -2,
      size: rawMiniStream.length,
    );

    final docProps = <DocumentProperty>[];
    for (final entry in streams.entries) {
      final name = entry.key;
      final data = entry.value;
      if (data.isEmpty) {
        docProps.add(DocumentProperty(name: name, startBlock: -2, size: 0));
      } else if (data.length < miniCutoff) {
        docProps.add(DocumentProperty(
          name: name,
          startBlock: miniStartBlocks[name]!,
          size: data.length,
        ));
      } else {
        docProps.add(DocumentProperty(
          name: name,
          startBlock: -2,
          size: data.length,
        ));
      }
    }

    if (docProps.isNotEmpty) {
      root.childPropertyIndex = 1;
      for (var i = 0; i < docProps.length - 1; i++) {
        docProps[i].nextChildIndex = i + 2;
      }
      docProps.last.nextChildIndex = -1;
    }

    final allProperties = <Property>[root, ...docProps];
    while (allProperties.length % 4 != 0) {
      allProperties.add(EmptyProperty(name: ''));
    }

    final sectors = <Uint8List>[];
    final fatChain = <int>[];

    int allocateChain(Uint8List data) {
      if (data.isEmpty) return -2;
      final start = sectors.length;
      final numSecs = (data.length + sectorSize - 1) ~/ sectorSize;
      for (var i = 0; i < numSecs; i++) {
        final sec = Uint8List(sectorSize);
        final srcStart = i * sectorSize;
        final srcEnd = (srcStart + sectorSize <= data.length)
            ? srcStart + sectorSize
            : data.length;
        sec.setRange(0, srcEnd - srcStart, data.sublist(srcStart, srcEnd));
        sectors.add(sec);

        final nextSec =
            (i == numSecs - 1) ? BATConstants.endOfChain : (start + i + 1);
        fatChain.add(nextSec);
      }
      return start;
    }

    for (final doc in docProps) {
      final data = streams[doc.name]!;
      if (data.length >= miniCutoff) {
        doc.startBlock = allocateChain(data);
      }
    }

    if (rawMiniStream.isNotEmpty) {
      root.startBlock = allocateChain(miniStreamBytes);
    } else {
      root.startBlock = -2;
    }

    final propBytesBuilder = BytesBuilder(copy: false);
    for (final p in allProperties) {
      propBytesBuilder.add(p.toBytes());
    }
    final propertyStart = allocateChain(propBytesBuilder.toBytes());

    var sbatStart = -2;
    var sbatCount = 0;
    if (miniFatValues.isNotEmpty) {
      final numMiniFatSectors = (miniFatValues.length + 127) ~/ 128;
      sbatStart = sectors.length;
      sbatCount = numMiniFatSectors;
      for (var i = 0; i < numMiniFatSectors; i++) {
        final chunk = miniFatValues.sublist(
          i * 128,
          (i + 1) * 128 <= miniFatValues.length
              ? (i + 1) * 128
              : miniFatValues.length,
        );
        sectors.add(BATBlock(chunk).toBytes(sectorSize));
        final nextSec = (i == numMiniFatSectors - 1)
            ? BATConstants.endOfChain
            : (sbatStart + i + 1);
        fatChain.add(nextSec);
      }
    }

    var numFatSectors = (sectors.length + 1 + 127) ~/ 128;
    while ((sectors.length + numFatSectors + 127) ~/ 128 > numFatSectors) {
      numFatSectors++;
    }

    final fatStartSector = sectors.length;
    final fatSectorIndices = <int>[];
    for (var i = 0; i < numFatSectors; i++) {
      fatSectorIndices.add(fatStartSector + i);
      fatChain.add(BATConstants.fatSector);
    }

    for (var i = 0; i < numFatSectors; i++) {
      final chunk = fatChain.sublist(
        i * 128,
        (i + 1) * 128 <= fatChain.length ? (i + 1) * 128 : fatChain.length,
      );
      sectors.add(BATBlock(chunk).toBytes(sectorSize));
    }

    final header = HeaderBlock(
      bigBlockSize: sectorSize,
      bATCount: numFatSectors,
      propertyStart: propertyStart,
      sbatStart: sbatStart,
      sbatCount: sbatCount,
      xbatStart: -2,
      xbatCount: 0,
      bATArray: fatSectorIndices,
    );

    final out = BytesBuilder(copy: false);
    out.add(header.toBytes());
    for (final s in sectors) {
      out.add(s);
    }
    return out.toBytes();
  }
}

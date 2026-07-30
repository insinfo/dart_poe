# 02 — Arquitetura

## 2.1 Grafo de dependências (baixo → alto)

Espelha o POI. Setas = "depende de".

```
                          ┌──────────────────────────────────────────┐
                          │  poe.dart  (fachada pública / barrel)     │
                          └──────────────────────────────────────────┘
                                          ▲
        ┌───────────────┬─────────────────┼───────────────┬────────────────┐
        │               │                 │               │                │
   xssf/streaming   xssf/event       xssf/usermodel    hssf/*          (drawings)
   (SXSSF write)    (SAX read)       + xssf/model     (.xls BIFF)       ddf/*
        │               │                 │               │                │
        └───────────────┴───────┬─────────┘               │                │
                                ▼                          ▼                │
                    ┌────────────────────┐         ┌──────────────┐         │
                    │ ooxml/schema (CT*) │         │   poifs/*    │◄────────┘
                    │  (subst. XMLBeans) │         │  (OLE2/CFB)  │
                    └────────────────────┘         └──────────────┘
                                ▼                          ▲
                    ┌────────────────────┐                 │
                    │    ooxml/opc       │                 │
                    │ (ZipPackage, part, │                 │
                    │  rels, contenttypes)│                │
                    └────────────────────┘                 │
                                ▼                           │
   ┌──────────────────────────────────────────────────────────────────────┐
   │  ss/  (API comum: usermodel interfaces, util CellReference/ranges,     │
   │        DateUtil, BuiltinFormats, format/, formula/)   ← PORTE FIEL POI │
   └──────────────────────────────────────────────────────────────────────┘
                                ▼
   ┌──────────────────────────────────────────────────────────────────────┐
   │  common/  (INFRA REUTILIZADA — pura)                                   │
   │  zip/ · xml/ · io/ (binário LE) · crypto/ · util/ · store/ (TempStore) │
   └──────────────────────────────────────────────────────────────────────┘
```

**Regra de ouro:** o núcleo `common/` + `ss/` + `ooxml/` + `xssf/` **não importa `dart:io`**.
Somente as implementações concretas de `store/` (backend/Flutter) o fazem, via conditional import.

## 2.2 Estrutura de `lib/`

```
lib/
  poe.dart                         # fachada: exporta a API pública (POI-like) + açúcar Dart

  src/
    common/                        # ── INFRA (copiada dos projetos Dart, pura) ──
      io/
        little_endian.dart         # LittleEndian LE r/w sobre ByteData  (porte de util/LittleEndian)
        byte_input.dart            # LittleEndianInput + impls (memory/stream)
        byte_output.dart           # LittleEndianOutput + impls
        bit_field.dart             # BitField/BitFieldFactory (porte de util/BitField)
      zip/                         # ← copiar de xlsx_editor/lib/src/zip (ZIP+DEFLATE puro)
        zip_archive.dart
        codecs/zlib/{deflate,inflate,_huffman_table}.dart
        util/{crc32,byte_order,input_stream,output_stream,...}.dart
      xml/                         # ← copiar de xlsx_editor/lib/src/xml (SAX+DOM+serializer)
        sax.dart  dom.dart  serializer.dart
      crypto/                      # [Fase 10] md5/sha1/sha256/sha512/hmac/aes/rc4 (colhidos)
      util/                        # StringUtil, IOUtils, LocaleUtil, HexDump  (porte de util/)
      store/
        temp_store.dart            # interface TempStore + ByteSource/ByteSink (abstração I/O)
        temp_store_memory.dart     # impl. em memória (web / default)
        temp_store_io.dart         # impl. dart:io (backend/Flutter) — via conditional import
        temp_store_stub.dart       # stub p/ conditional import

    ss/                            # ── API COMUM (PORTE FIEL de org.apache.poi.ss) ──
      usermodel/                   # interfaces + enums
        workbook.dart sheet.dart row.dart cell.dart cell_type.dart cell_value.dart
        cell_style.dart font.dart color.dart data_format.dart
        horizontal_alignment.dart vertical_alignment.dart border_style.dart
        fill_pattern_type.dart indexed_colors.dart builtin_formats.dart
        rich_text_string.dart hyperlink.dart comment.dart name.dart
        date_util.dart data_formatter.dart workbook_factory.dart creation_helper.dart
      util/                        # endereçamento
        cell_reference.dart cell_address.dart area_reference.dart
        cell_range_address.dart cell_range_address_list.dart cell_util.dart
      format/                      # [Fase 5] CellFormat, CellNumberFormatter, CellDateFormatter...
      formula/                     # [Fase 7] parser, ptg/, eval/, functions/, FormulaRenderer

    ooxml/                         # ── OOXML ──
      opc/                         # Open Packaging Conventions (porte de openxml4j/opc)
        opc_package.dart zip_package.dart package_part.dart package_part_name.dart
        package_relationship.dart package_relationship_collection.dart
        content_type_manager.dart content_types.dart packaging_uri_helper.dart
        package_access.dart relationship_types.dart
      schema/                      # ── SUBSTITUTO DO XMLBeans (modelo tipado à mão) ──
        spreadsheetml/
          ct_workbook.dart ct_sheet.dart ct_worksheet.dart ct_sheet_data.dart
          ct_row.dart ct_cell.dart ct_cell_formula.dart
          ct_sst.dart ct_rst.dart ct_rich_text_run.dart
          ct_stylesheet.dart ct_font.dart ct_fill.dart ct_border.dart
          ct_xf.dart ct_num_fmt.dart ct_cell_style.dart ct_color.dart
          st_enums.dart                 # enums simples (ST_*)
        _xml_binding.dart               # helpers de (de)serialização comuns (attr/child/text)

    xssf/                          # ── XLSX (porte fiel de poi-ooxml/xssf) ──
      model/
        shared_strings_table.dart styles_table.dart themes_table.dart
      usermodel/
        xssf_workbook.dart xssf_sheet.dart xssf_row.dart xssf_cell.dart
        xssf_cell_style.dart xssf_font.dart xssf_color.dart xssf_data_format.dart
        xssf_rich_text_string.dart xssf_relation.dart xssf_creation_helper.dart
      streaming/                   # [Fase 6] SXSSF write
        sxssf_workbook.dart sxssf_sheet.dart sxssf_row.dart sxssf_cell.dart
        sheet_data_writer.dart streaming_sheet_writer.dart
      eventusermodel/              # [Fase 6] SAX read
        xssf_reader.dart xssf_sheet_xml_handler.dart read_only_shared_strings_table.dart

    poifs/                         # [Fase 9] OLE2/CFB — .xls e XLSX cifrado
      filesystem/ property/ storage/ common/
    hssf/                          # [Fase 9] .xls BIFF8
      record/ model/ usermodel/
    ddf/                           # [Fase 8] Escher (desenhos/imagens/comentários)
```

## 2.3 Fronteiras de módulo e regras de import

| Camada | Pode importar | **NÃO** pode importar |
|---|---|---|
| `common/io`, `common/zip`, `common/xml`, `common/crypto`, `common/util` | só `dart:` | qualquer outra camada `poe`, `dart:io` |
| `common/store` (interface + memory) | só `dart:` | `dart:io` (fica no `_io`) |
| `common/store/temp_store_io.dart` | `dart:io` | — (isolado por conditional import) |
| `ss/*` | `common/*` | `ooxml`, `xssf`, `hssf`, `dart:io` |
| `ooxml/opc` | `common/*` | `xssf`, `ss/formula`, `dart:io` |
| `ooxml/schema` | `common/xml`, `common/util` | `xssf`, `ss/usermodel` (schema é POJO puro) |
| `xssf/*` | `common/*`, `ss/*`, `ooxml/*` | `dart:io`, `hssf` |
| `hssf/*` | `common/*`, `ss/*`, `poifs/*`, `ddf/*` | `xssf`, `dart:io`* |
| `poifs/*` | `common/*` | `ss`, `xssf`, `hssf` |

\* `poifs`/`hssf` operam sobre bytes; qualquer acesso a disco passa por `common/store`.

**Teste automatizado de arquitetura:** um script em `tools/check_layering.dart` percorre os
imports e reprova violações (ver [09-testes-e-fidelidade.md](09-testes-e-fidelidade.md)).

## 2.4 Portabilidade — abstração de I/O concreta

O único ponto que precisa de `dart:io` é o **spill para disco** do streaming e a **leitura de
arquivos grandes** do backend. Encapsulamos assim:

```dart
// common/store/temp_store.dart  (puro)
abstract interface class TempStore {
  ByteSink openSink(String id);          // escreve chunks
  ByteSource openSource(String id);      // relê chunks
  void release(String id);
}
abstract interface class ByteSink   { void add(List<int> bytes); Future<void> close(); }
abstract interface class ByteSource { Stream<List<int>> read(); int get length; }

TempStore createTempStore() => createTempStoreImpl();   // resolvido por conditional import
```

```dart
// resolução por plataforma (sem tocar dart:io no núcleo):
import 'temp_store_stub.dart'
    if (dart.library.io) 'temp_store_io.dart'      // backend/Flutter
    if (dart.library.js_interop) 'temp_store_memory.dart';  // web
```

- **`temp_store_memory.dart`** — buffers `Uint8List` em memória (default e web). Mantém o
  orçamento de memória do streaming; só não descarrega para disco.
- **`temp_store_io.dart`** — usa `Directory.systemTemp` + `RandomAccessFile` (POI usa temp files
  no `SXSSF`). Único arquivo do projeto que importa `dart:io`.

Assim, `import 'package:poe/poe.dart'` compila em **web, backend e Flutter** sem mudanças no
código do usuário; a plataforma escolhe a implementação de `TempStore` em tempo de compilação.

## 2.5 Por que espelhar os pacotes do POI

Manter `common ↔ util`, `ss`, `ooxml/opc ↔ openxml4j`, `xssf`, `poifs`, `hssf`, `ddf` com os
mesmos limites do POI dá três vantagens diretas ao requisito de **fidelidade**:

1. **Rastreabilidade 1:1** — cada arquivo Dart aponta para a classe Java equivalente (comentário
   `// port of org.apache.poi.ss.util.CellReference`), facilitando revisão e diff de algoritmo.
2. **Caminho mínimo isolável** — dá para entregar XLSX (common+ss+ooxml+xssf) sem tocar em
   `poifs`/`hssf`, exatamente como o POI separa `poi-ooxml` de `poi`.
3. **Evolução incremental** — Word/PPT/`.xls` entram como novos pacotes irmãos sem refatorar o
   núcleo.

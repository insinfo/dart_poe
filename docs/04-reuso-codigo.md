# 04 — Inventário de Reúso ("Colheita") e Regras de Pureza

Levantamento dos projetos irmãos em `C:\MyDartProjects`. **"Puro"** = importa apenas bibliotecas
`dart:` do core (`dart:typed_data`, `dart:convert`, `dart:math`, `dart:core`, `dart:async`).

> **Princípio (P3):** só **infraestrutura** é copiada. Semântica de Excel é portada do POI. Todo
> arquivo copiado recebe cabeçalho de proveniência: `// harvested from <projeto>/<caminho> — pure`.

## 4.1 A mina de ouro: `xlsx_editor`

`C:\MyDartProjects\xlsx_editor\lib\src\` — stack XLSX puro, zero deps pub, ~11.400 LOC no núcleo:

| Subpasta | LOC | Copiar para | Uso |
|---|---:|---|---|
| `zip/` (deflate 3482, inflate 907, crc32, streams, `zip_archive` 379) | 5.619 | `common/zip/` | **ZIP+DEFLATE completo (r/w)** — base do XLSX |
| `xml/` (`sax` 505, `dom` 392, `serializer` 80) | 977 | `common/xml/` | **XML SAX+DOM+writer** feito para OOXML |
| `zip/util/` (`byte_order`, `input_stream`, `output_stream`, memory streams) | ⊂ zip | `common/io/` | I/O binário endian-aware (base p/ futuro BIFF) |
| `xlsx/` (`xlsx_reader` 588, `xlsx_writer` 506, `xlsx_blank`) | 1.191 | **referência** p/ `xssf/` | leitor/escritor XLSX funcional — **oráculo**, não estrutura |
| `model/` (`workbook` 628, `styles`) | 628 | **referência** p/ `ss`+`xssf` | modelo de dados — comparar, não copiar cru |
| `formula/` (tokenizer/parser/AST/evaluator/engine/localization) | 1.686 | **referência** p/ `ss/formula` (Fase 7) | acelerador do motor de fórmulas |
| `numfmt/` (`number_format`) | 1.170 | **referência** p/ `ss/format` (Fase 5) | formatação numérica |
| `util/` (`cell_ref`) | 120 | **referência** p/ `ss/util/CellReference` | A1 ↔ (row,col) |

**Decisão:** `zip/` e `xml/` são **copiados como estão** (infra pura, já validada em produção pelo
editor). `xlsx/`, `model/`, `formula/`, `numfmt/`, `util/` servem de **referência/oráculo**: a
implementação canônica segue o POI, mas cruzamos comportamento e testes com o `xlsx_editor` para
pegar bugs cedo.

> ⚠️ Não trazer nada de `xlsx_editor` que importe `package:web`/`dart:html` (todo o
> `components/`, `render/`, `ui/`, `layout/`). O núcleo alvo é headless.

## 4.2 ZIP / DEFLATE — quatro cópias puras disponíveis (redundância = validação)

| Origem | Conteúdo | Puro | Nota |
|---|---|:---:|---|
| **`xlsx_editor/lib/src/zip/`** | ZIP r/w + deflate + inflate + crc32 | ✅ | **escolhido** |
| `docx_rendering/lib/src/docx_rendering/zip/` | idem + `zlib_codec.dart` | ✅ | duplicata (o resto do docx_rendering **não** é puro) |
| `docx_dart/lib/src/internal/archive/` + `opc/internal_zip.dart` | engine + wrapper ZIP p/ OPC | ✅ | `internal_zip.dart` é boa referência de ZIP orientado a OPC |
| `jsPDF/lib/src/libs/zlib.dart` | zlib compacto standalone | ✅ (pubspec sem deps) | **cross-check** independente |
| `pdfbox_dart/.../compression/deflate/` | INFLATE (FlateDecode) | ✅ (subárvore) | referência alternativa de inflate |

ZIP64 (necessário só para >65.535 entradas ou >4 GB — relevante em `SXSSF` gigante) **não** está
nessas cópias; acrescentar na Fase 6 portando de `xssf/streaming/Zip64Impl`.

## 4.3 XML

| Origem | Conteúdo | Puro | Nota |
|---|---|:---:|---|
| **`xlsx_editor/lib/src/xml/`** | SAX (505) + DOM (392) + serializer (80) | ✅ | **escolhido** — feito p/ OOXML |
| `pdfbox_dart/.../utils/xml/core/xml/` | port completo do `package:xml` (nodes/entities/builder/dtd) | ✅ | fallback pesado se precisar de XPath/entidades |

`docx_rendering` (usa `package:web` DOMParser) e `docx_dart` (usa `package:xml`) → **descartados**
por não serem puros.

## 4.4 I/O binário little-endian

| Origem | Conteúdo | Puro | Nota |
|---|---|:---:|---|
| `xlsx_editor/lib/src/zip/util/` | streams endian-aware sobre `ByteData`/`Uint8List` | ✅ | base p/ `common/io` |
| `access_to_dart/packages/jackcess_dart/lib/src/*_reader.dart` | parsing LE de records (data page/row/table def) | ✅ | **exemplos de estilo** p/ futuro BIFF |

Complementar com porte fiel de `util/LittleEndian`, `util/BitField`, `util/StringUtil` do POI
(a semântica de string BIFF é sutil — portar, não improvisar).

## 4.5 Criptografia (Fase 10 — arquivos protegidos)

Não há uma lib cripto pura única, mas as primitivas existem espalhadas e **puras**:

| Primitiva | Origem | Puro | Nota |
|---|---|:---:|---|
| MD5, SHA-256, HMAC-SHA256 | `dpgsql/lib/src/crypto/crypto.dart` (462) | ✅ | limpo, tabelas constantes |
| MD5 + RC4 (deriv. de chave estilo Office/PDF) | `jsPDF/lib/src/pdf_security.dart` (387) | ✅ | converter API string→bytes |
| RC4 (byte-oriented) | `tlslite/lib/src/utils/dart_rc4.dart` | ✅ | XLS legado / CryptoAPI |
| AES (todas as chaves) | `tlslite/.../dart_aes.dart` + `rijndael_slow.dart` (1238) | ✅ | ignorar o exemplo de `aes.dart` que puxa pointycastle |
| AES-GCM / AES-CCM | `tlslite/.../dart_aesgcm.dart`, `dart_aesccm.dart` | ✅ | modos autenticados p/ OOXML *agile* |

**Lacunas:** **SHA-1** e **SHA-512** (agile usa SHA-512; standard/legado usa SHA-1) **não** foram
encontrados puros. Copiar do fonte vendorizado de `package:crypto` em
`dart_quill/build/e2e/packages/crypto/src/` (`sha1.dart`, `sha512_*.dart`) — `package:crypto` é
puro Dart. **Não** usar `tlslite/tlshashlib.dart`/`tlshmac.dart`/`cryptomath.dart` (envolvem
`package:crypto`/`pointycastle`).

## 4.6 OLE2/CFB e BIFF (Fase 9 — `.xls`)

| Origem | Conteúdo | Puro | Nota |
|---|---|:---:|---|
| `access_to_dart/packages/jackcess_dart/lib/src/ole/compound_file_reader.dart` (103) | MS-CFB: valida `D0CF11E0`, header + **1º** setor de diretório | ✅ | **esqueleto** — não segue cadeias FAT/miniFAT/DIFAT |
| `.../ole/vba_decompressor.dart` (92) | MS-OVBA RLE decompress | ✅ | **reutilizável** (POI também implementa) |
| `.../ole/vba_project_reader.dart` | leitura de projeto VBA | ✅ | referência |

**Realidade:** não existe parser BIFF em Dart em lugar algum, e o CFB é um proof-of-concept. O
suporte a `.xls` é **quase do zero**: terminar o CFB (cadeias FAT/miniFAT/DIFAT, árvore RB de
properties) portando de `poifs`, depois portar os 154 records BIFF de `hssf/record`. Fase 9.

## 4.7 Projetos sem conteúdo reutilizável (registro)

`marlin`, `zap_bot`, `aggr`, `canvas-editor-port`, `canvas_text_editor` (UI/`package:web`);
`sqlite_dart`/`oracledb_dart`/`postgres_fork`/`pg8000`/`eloquent_dart` (drivers DB; auth envolve
`package:crypto`, exceto `dpgsql`); `coreutils` (FFI win32); `itext` (pointycastle/archive/xml);
`dart_graphics`/`dart_ocr`/`jpeg2000`/`pdfium_dart` (gráficos/imagem); `argon2`/`jose`
(pointycastle/asn1); demais — nada relevante para planilhas.

## 4.8 Plano de colheita (o que copiar já na Fase 0/1)

```
xlsx_editor/lib/src/zip/  ─────────────►  poe/lib/src/common/zip/   (cópia integral)
xlsx_editor/lib/src/xml/  ─────────────►  poe/lib/src/common/xml/   (cópia integral)
xlsx_editor/lib/src/zip/util/ ─────────►  poe/lib/src/common/io/    (base binária)
```

Após copiar: rodar o **gate de pureza** (nenhum `package:`/`dart:io`), renomear `library;`
conforme a árvore `poe`, e escrever **testes de fumaça** (deflate↔inflate round-trip; parse+serialize
de um XML de exemplo) para garantir que a cópia veio íntegra. Ver [08-roadmap.md](08-roadmap.md) Fase 0.

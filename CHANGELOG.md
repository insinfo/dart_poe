# Changelog

Todas as mudanças relevantes do `poe`. Formato baseado em *Keep a Changelog*.
Ver `docs/08-roadmap.md` para o plano por fase.

## [Não lançado]

### Adicionado (Criptografia e Decriptação de Workbooks Protegidos — Fase 8.11)
- **Módulo de criptografia 100% puro Dart (`lib/src/common/crypto/`)**:
  - Implementação autossuficiente com zero dependências externas no `pubspec.yaml` e zero `dart:io`.
  - Algoritmos de digest: `md5` (RFC 1321), `sha1` (FIPS 180-4), `sha256` (FIPS 180-4), `sha512` (FIPS 180-4 implementado em pares de palavras de 32-bit `(wh, wl)` imunes a overflow de 64-bit para suporte unificado em Dart VM e Web).
  - Autenticação e ciphers: `hmac` (HMAC-SHA1, HMAC-SHA256, HMAC-SHA512), `rc4` (stream cipher) e `aes` (AES-128 e AES-256 com modos ECB e CBC).
- **Decriptação POIFS OLE2 / OOXML (`lib/src/poifs/crypt/`)**:
  - `EncryptionInfo`: parser de metadados de criptografia para os modos Standard (ECMA-376 binário v2..v4 minor 2) e Agile (v4 minor 4 com descritor XML).
  - `StandardDecryptor`: decriptação padrão ECMA-376 (AES-128 ECB + SHA-1 com 50.000 iterações e `fillAndXor` 0x36/0x5c).
  - `AgileDecryptor`: decriptação ágil OOXML com descritor XML (SHA-512/SHA-256, 100.000 iterações, IV dinâmico por segmento de 4096 bytes e AES CBC).
  - `Decryptor`: classe base e fábrica `Decryptor.getInstance(info)` com senha padrão `'VelvetSweatshop'`.
  - **Integração transparente no `WorkbookFactory.create(bytes, {String? password})`**: detecção automática de stream `EncryptionInfo` em contêineres OLE2, validação de senha e decriptação para carregar o `XSSFWorkbook` resultante diretamente.

### Adicionado (Hyperlinks e AutoFilter — XSSF e HSSF)
- **Interfaces e Usermodel**:
  - `Hyperlink` e `CreationHelper` (`CreationHelper.createHyperlink()`).
  - Métodos `sheet.autoFilter`, `sheet.setAutoFilter(range)`, `cell.hyperlink = ...` e `cell.hyperlink`.
- **Implementação XSSF**:
  - `XSSFHyperlink` com tipos URL, FILE, EMAIL e DOCUMENT.
  - Serialização e desserialização de `<hyperlinks>` e `<autoFilter>` no `worksheet.xml`.
  - Criação automática de relacionamentos OPC externos (`XSSFRelation.relHyperlink`) com geração de ID dinâmico `rId`.
- **Implementação HSSF**:
  - `ClassID` para identificação de monikers OLE2 (`std`, `url`, `file`).
  - `AutoFilterInfoRecord` (0x009D): número de colunas com autofiltro persistido e lido do stream BIFF8.
  - `HyperlinkRecord` (0x01B8): suporte completo aos flags `HLINK_URL`, `HLINK_FILE`, `HLINK_UNC`, moniker de arquivo relativo/absoluto e limpeza de terminador nulo `\0`.
  - Integração no leitor e no gerador de bytes do `HSSFWorkbook`.

### Adicionado (HSSF — layout de planilha, registros de célula e HSSFFormulaEvaluator)
- **Registros BIFF8 de layout e visualização de planilha**:
  - `MergeCellsRecord` (0x00E5): serialização e parsing de regiões retangulares de células mescladas, totalmente integrado a `sheet.addMergedRegion()` e `sheet.mergedRegions`.
  - `ColumnInfoRecord` (0x007D) e `DefaultColWidthRecord` (0x0055): larguras de coluna e padrão de planilha persistidos e restaurados via `sheet.setColumnWidth()` e `sheet.getColumnWidth()`.
  - `WindowTwoRecord` (0x023E) e `PaneRecord` (0x0041): controle de opções visuais da janela da planilha (exibição de linhas de grade, cabeçalhos e congelamento de painéis/freeze panes).
- **Registros adicionais de célula BIFF8**:
  - `BoolErrRecord` (0x0205): leitura e escrita de células com valores booleanos (`true`/`false`) e códigos de erro.
  - `StringRecord` (0x0207): armazenamento e recuperação do resultado textual em cache de fórmulas BIFF8.
- **`RecordInputStream` com suporte a `ContinueRecord` (0x003C)**:
  - Leitura transparente e contínua de registros grandes encadeados via blocos ContinueRecord.
- **`HSSFFormulaEvaluator`**:
  - Avaliador de fórmulas compatível com o POI (`evaluate`, `evaluateInCell`, `evaluateAll`) operando diretamente sobre o modelo `HSSFWorkbook`.
  - Exportado no barrel `lib/poe.dart` junto com os novos registros de planilha.

### Adicionado (HSSF — estilos, fórmulas BIFF e mais funções XSSF)
- **Estilos HSSF (`.xls`) ligados de ponta a ponta**: `HSSFFontRecord` (0x0031), `ExtendedFormatRecord`
  (0x00E0), `FormatRecord` (0x041E), `PaletteRecord` (0x0092) e `StyleRecord` (0x0293) registrados no
  `RecordFactory`. `HSSFWorkbook` ganhou o campo `stylesTable` (`HSSFStylesTable`): `fromBytes`
  reconstrói a tabela real de fontes/formatos/XFs/paleta a partir dos records globais (com fallback
  para os defaults quando o arquivo não traz nenhum); cada célula lida (Label/Number/RK/MulRK/
  MulBlank/Formula/Blank) recebe `cell.cellStyle = HSSFCellStyle(stylesTable, xfIndex)`.
  `createCellStyle()`/`createFont()`/`createDataFormat()` deixaram de lançar `UnsupportedError` e
  passam a operar sobre a tabela real; `saveToBytes()` emite os records FONT*/FORMAT*/XF*/PALETTE
  logo após o BOF e grava o `xfIndex` real de cada célula (em vez de um valor fixo). Exportados no
  barrel `lib/poe.dart`: `hssf_cell_style.dart`, `hssf_font.dart`, `hssf_styles_table.dart`.
- **Fórmulas BIFF reais (tokens Ptg) em `.xls`**: `FormulaRecord` agora carrega os bytes crus do
  campo `rgce` (`tokenBytes`), com parse fiel de `chn`/`cce`/tokens e serialização simétrica. Na
  leitura, `HSSFWorkbook` decodifica os tokens via `decodePtgBytesToFormula` + `exprToFormula` e
  popula a célula com a fórmula textual real (`cellFormula` deixa de expor só o valor em cache); na
  escrita, tenta codificar a fórmula textual de volta para tokens Ptg (`parseFormula` +
  `encodeFormulaToPtgBytes`), com fallback silencioso (grava só o valor, como antes) quando a
  fórmula usa recurso fora do escopo atual do codec (referência/intervalo 3D, função não mapeada).
- **Novas funções de fórmula (motor `ss/formula`, disponíveis via `XSSFFormulaEvaluator`)**:
  `WEEKDAY`, `DATEDIF` (modos Y/M/D/MD/YM/YD), `IFS`, `SWITCH`, `HLOOKUP`, `ROW`, `COLUMN`, `ROWS`,
  `COLUMNS`, `ISERR`, `IFNA`, `PROPER`, `TEXT` (com máscara de número e de data).

### Adicionado (HSSF/.xls — records de célula)
- **Records BIFF de célula**: `RKRecord` (0x027E), `MulRKRecord` (0x00BD), `MulBlankRecord`
  (0x00BE) e `LabelRecord` (0x0204), com parse + serialize (round-trip) e wiring no
  `RecordFactory` e no leitor de planilhas do `HSSFWorkbook`.
- **`decodeRk`** (porte de `RKUtil.decodeNumber`): reconstrói o double IEEE754 via `ByteData`
  em vez do `<<34` do POI, para funcionar também na **web** (int de 53 bits). `.xls` reais do POI
  passam a ler bem mais células (texto via Label/LabelSST + números via RK/MulRK/Number).
- `RecordFactory.createRecords` encerra no padding de zeros (sid 0), evitando records espúrios.

### Corrigido
- **POIFS (OLE2/CFB)**: a condição de término da cadeia FAT/mini-FAT era `next >= endOfChain`
  (`endOfChain == -2`), que interrompia a cadeia no **primeiro setor** para qualquer ponteiro
  válido (≥ 0). Corrigido para `next < 0` (todos os sentinelas do CFB são negativos). Isso
  destravou a leitura de streams com mais de um (mini)setor — `.xls` reais do POI agora abrem.
- **HSSF `FormulaRecord`**: `dataSize` (16) não batia com os bytes serializados; ajustado para o
  layout BIFF8 fiel (`rw/col/ixfe/result/grbit/chn/cce` = 22 bytes).
- Removidos 6 avisos do analyzer (imports não usados e `@override` em métodos fora das interfaces).

### Adicionado
- **Fase 8.0 — Fundação**
  - Estrutura `lib/src/{common,ss,ooxml,xssf}`.
  - Infra pura colhida do `xlsx_editor` (Dart puro, zero deps): `common/zip` (ZIP/DEFLATE r/w),
    `common/xml` (SAX + DOM + serializer).
  - `common/io/little_endian.dart` (porte de `util/LittleEndian`).
  - `common/store` — `TempStore` (interface + impl. em memória + impl. `dart:io`) resolvido por
    *conditional import* para portabilidade web/backend/Flutter.
  - `common/util/iterables.dart` (`firstOrNull` puro, sem `package:collection`).
  - Gate de pureza `tools/check_purity.dart` (reprova `package:*`/`dart:io` no núcleo).
- **Fase 8.1 — Núcleo `ss` (porte fiel do POI)**
  - `ss/util`: `CellReference`, `CellAddress`, `CellRangeAddress` (+ lista).
  - `ss/usermodel`: `DateUtil` (com o bug do ano bissexto 1900 e windowing 1904, `isADateFormat`),
    `BuiltinFormats`, `CellType`, `CellValue` (união selada Dart 3), enums de estilo
    (`HorizontalAlignment`, `VerticalAlignment`, `BorderStyle`, `FillPatternType`, `FontUnderline`).
  - Interfaces `Workbook`/`Sheet`/`Row`/`Cell`/`CellStyle`/`Font` + `WorkbookFactory` (FileMagic).
- **Fase 8.2 — OPC (Open Packaging Conventions)**
  - `OPCPackage`/`ZipPackage`, `PackagePart`, `PackageRelationship`(Collection),
    `ContentTypeManager`, `PackagingURIHelper` — respaldados no `ZipArchive` preservador.
- **Fase 8.3+8.4 — XSSF ler/escrever XLSX (🏁 MVP)**
  - `xssf/model`: `SharedStringsTable` (dedup), `StylesTable` (fonts/fills/borders/numFmts/cellXfs).
  - `xssf/usermodel`: `XSSFWorkbook`/`Sheet`/`Row`/`Cell`/`CellStyle`/`Font`, `XSSFRelation`.
  - Suporta: número, texto, booleano, data, fórmula (string + valor em cache), estilos básicos,
    merges e larguras de coluna. Lê `.xlsx` reais do POI.
- **Fase 8.6 — Streaming (planilhas grandes)**
  - `xssf/streaming` (SXSSF): escrita com memória limitada (janela de linhas + spill via `TempStore`,
    serialização direta de `<row>`/`<c>` como texto).
  - `xssf/eventusermodel`: `XSSFReader` + handler SAX + `StreamingCell` (leitura O(1) por linha).
- **Fase 8.5 — DataFormatter (formatação de exibição)**
  - `ss/usermodel/DataFormatter` + `ss/format` (`NumberSection`, `DateSection`).
  - Números: General, decimais fixas, agrupamento de milhar, percentual, seções +/−/0,
    negativos com parênteses, literais/moeda, tokens `_`/`*`. Separadores en-US (padrão POI).
  - Datas/horas: `y/m/d/h/s`, nomes de mês/dia (en-US), AM/PM (12h), ambiguidade m=mês vs minuto.
- **Fase 8.7 — Motor de fórmulas (fatia inicial)**
  - `ss/formula`: tokenizer + parser descendente recursivo + AST selado + `exprToFormula`
    (renderer para round-trip da string) — adaptados de `xlsx_editor` (Dart puro).
  - `FormulaEvaluator` (avaliação sobre o modelo do poe) com coerção de tipos e propagação de erro
    no espírito do `OperandResolver` do POI; `XSSFFormulaEvaluator` (`evaluate`/`evaluateInCell`/
    `evaluateAll`) com memoização e detecção de ciclo, resolvendo fórmulas dependentes.
  - Funções (~70 totais): SUM, PRODUCT, AVERAGE, MIN, MAX, COUNT, COUNTA, ABS, INT, MOD, SQRT, POWER, ROUND(UP/DOWN),
    IF, IFERROR, AND, OR, NOT, TRUE, FALSE, CONCATENATE/CONCAT, LEN, LEFT, RIGHT, MID, UPPER, LOWER,
    TRIM, VALUE, VLOOKUP, INDEX, MATCH, DATE, TIME, YEAR, MONTH, DAY, HOUR, MINUTE, SECOND, TODAY, NOW, EDATE, EOMONTH,
    SUMIF, COUNTIF, AVERAGEIF, SUMIFS, COUNTIFS, AVERAGEIFS, CEILING, FLOOR, TRUNC, SIGN, RAND, RANDBETWEEN, PI, DEGREES, RADIANS, SIN, COS, TAN,
    REPLACE, SUBSTITUTE, EXACT, REPT, FIND, SEARCH, T, ISBLANK, ISNUMBER, ISTEXT, ISNONTEXT, ISLOGICAL, ISERROR, ISNA, NA, N, TYPE, CHOOSE, XLOOKUP.
- **Fase 8.8 — Fidelidade de Round-Trip em XLSX**
  - Preservação de elementos XML não modelados em `worksheet.xml` (`sheetViews`, `pageMargins`, `pageSetup`, `conditionalFormatting`, `dataValidations`, `drawing`, `tableParts`, `extLst`, etc.) e `workbook.xml` (`bookViews`, `definedNames`, `extLst`, etc.).
  - Reconstrução de XML com ordenação estrita conforme o esquema XSD formal do OpenXML (SpreadsheetML), permitindo edição não-destrutiva de arquivos `.xlsx` complexos gerados pelo Excel/LibreOffice/Google Sheets.
- **Fase 8.9 — Desenhos, Imagens e Comentários em XLSX**
  - Interfaces `PictureData`, `ClientAnchor`, `Drawing` e `Comment` (`ss/usermodel`).
  - Implementações XSSF: `XSSFClientAnchor`, `XSSFPictureData`, `XSSFPicture`, `XSSFDrawing` (DrawingML `xdr:wsDr`), `CommentsTable` e `XSSFComment` (suporte a `/xl/comments{N}.xml`).
  - Métodos `workbook.addPicture(bytes, format)`, `sheet.createDrawingPatriarch()`, `drawing.createCellComment(anchor)` e propriedade `cell.cellComment`.
- **Fase 8.10a — Contêiner POIFS (OLE2 / CFB para `.xls`)**
  - Utilitários `LittleEndianInput` e `LittleEndianOutput` para E/S binária Little-Endian com buffer em memória.
  - Decodificação de `FileMagic` (`ole2`, `ooxml`, `xml`).
  - `HeaderBlock` (cabeçalho de 512 bytes com magic `0xD0CF11E0A1B11AE1`), `BATBlock` (tabelas FAT, Mini FAT e DIFAT).
  - Árvore de propriedades (`PropertyTable`, `Property`, `DirectoryProperty`, `DocumentProperty`, `RootProperty`).
  - Classe `POIFSFileSystem` com suporte a `hasEntry()`, `getDocumentEntry()` e extração de streams de documentos via `DocumentInputStream` (percorrendo setores de 512 bytes e mini-setores de 64 bytes).
- `SheetDataWriter` agrega linhas em lote (flush por limiar de ~64 KB) em vez de `utf8.encode` +
  `add` por linha — escrita de 200k linhas caiu de ~14 s para ~4 s.
- `SharedStringsTable.toXmlString` serializa por `StringBuffer` (sem DOM).
- Cache de nomes de coluna no caminho quente de streaming.
- Bench (AOT, com aquecimento): 5.000 linhas ~114 ms · 50.000 ~790 ms · 200.000 ~4 s.

### Notas
- Fórmulas são armazenadas (string + cache) e o recálculo é marcado ao abrir
  (`calcPr fullCalcOnLoad="1"`); avaliação de fórmulas é fase posterior (8.7).
- Núcleo 100% `dart:` (zero dependências); compila para web (nenhum `dart:io` no núcleo).

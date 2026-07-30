# Changelog

Todas as mudanças relevantes do `poe`. Formato baseado em *Keep a Changelog*.
Ver `docs/08-roadmap.md` para o plano por fase.

## [Não lançado]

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

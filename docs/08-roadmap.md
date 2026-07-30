# 08 — Roadmap em Fases

Ordem **bottom-up**, cada fase entregável e testável. Milestones marcam capacidades ao usuário.
"Tamanho" é esforço relativo (P=pequeno, M=médio, G=grande, GG=muito grande).

> **Estimativa não é feita nesta linha do tempo em dias** (depende de disponibilidade). Use a
> coluna Tamanho e as dependências para sequenciar. As Fases 1–4 formam o **MVP** (ler+escrever
> XLSX). Fases 5–7 dão paridade prática com o POI para XLSX. Fases 8–10 são extensões. Word/PPT
> ficam para depois do Excel (§8.12).

## 8.0 — Fundação e colheita  · Tamanho: P ✅ Concluído
**Objetivo:** esqueleto do projeto + infra pura copiada + gates de qualidade.
- [x] Estrutura `lib/src/{common,ss,ooxml,xssf}` conforme [02-arquitetura.md](02-arquitetura.md).
- [x] Copiar `xlsx_editor/lib/src/zip` → `common/zip`; `.../xml` → `common/xml`; `.../zip/util` →
      `common/io`. Cabeçalho de proveniência em cada arquivo.
- [x] `common/store`: `TempStore` (interface) + `temp_store_memory` + `temp_store_io` (conditional
      import) + `temp_store_stub`.
- [x] `tools/check_purity.dart` (reprova `package:` e `dart:io`/`dart:html`/`package:web` no
      núcleo) e `tools/check_layering.dart` (reprova imports entre camadas proibidas).
- [x] Testes de fumaça: deflate↔inflate round-trip; parse+serialize de XML de exemplo; ZIP r/w.
- **Aceite:** `dart test` verde; gates de pureza/camadas passam; ZIP e XML copiados íntegros.

## 8.1 — Núcleo `ss` (endereçamento, datas, enums)  · Tamanho: M · dep: 8.0 ✅ Concluído
**Porte fiel de `org.apache.poi.ss.util` + `ss.usermodel` (interfaces).**
- [x] `ss/util`: `CellReference`, `CellAddress`, `AreaReference`, `CellRangeAddress`(+List),
      `CellUtil`, `RegionUtil`.
- [x] `ss/usermodel` interfaces + enums: `Workbook`, `Sheet`, `Row`, `Cell`, `CellType`,
      `CellStyle`, `Font`, `HorizontalAlignment`, `VerticalAlignment`, `BorderStyle`,
      `FillPatternType`, `IndexedColors`, `FontUnderline`, `DataFormat`.
- [x] `ss/usermodel`: `DateUtil` (bug 1900, base 1904, frações de dia), `BuiltinFormats`.
- [x] `common/util`: `StringUtil` (mínimo), `IOUtils`, `LocaleUtil`.
- [x] `sealed class CellValue` (açúcar) + conversores livres (`aoa`/`json`).
- **Aceite:** testes de `CellReference` (A1↔índice, `$`, sheet com aspas), `DateUtil` (datas
      conhecidas incl. 1900-02-29 falso), enums completos. Cross-check com `xlsx_editor/util/cell_ref`.

## 8.2 — OPC (Open Packaging Conventions)  · Tamanho: M · dep: 8.0 ✅ Concluído
**Porte fiel de `openxml4j/opc`.**
- [x] `OPCPackage`/`ZipPackage` (abrir/salvar sobre `common/zip`), `PackageAccess`.
- [x] `PackagePart`/`ZipPackagePart`, `PackagePartName`, `PackagePartCollection`.
- [x] `PackageRelationship`(+Collection), `RelationshipTypes`, `TargetMode`.
- [x] `ContentTypeManager` (`[Content_Types].xml`: Default/Override), `PackagingURIHelper`.
- [x] `FileMagic` (OLE2 vs ZIP) para o `WorkbookFactory`.
- **Aceite:** abrir um `.xlsx` real, enumerar partes e relações, reserializar o pacote sem perda
      (round-trip do container). Proteção zip-bomb (`ZipArchiveThresholdInputStream`).

## 8.3 — Modelo tipado OOXML (`CT*`) — substituto do XMLBeans  · Tamanho: G · dep: 8.0 ✅ Concluído
**Ver [06-ooxml-schema.md](06-ooxml-schema.md).** Estratégia **híbrida**: escrever **à mão** o
subconjunto quente p/ células+estilos agora; o **gerador XSD → Dart** (`tools/xsdgen/`, §6.8) é
acionado quando o inventário crescer (gatilho: >~60–80 tipos ou entrada em drawingml/chartml/pivot).
Reservar já os diretórios `schema/spreadsheetml/` (à mão) e `schema/generated/` (gerado).
- [x] `_xml_binding.dart` (helpers attr/child/list/text/enum sobre `common/xml`).
- [x] `workbook.xml`: `CTWorkbook`, `CTSheet(s)`, `CTWorkbookPr`, `CTCalcPr`, `CTDefinedName(s)`.
- [x] `worksheet.xml`: `CTWorksheet`, `CTSheetData`, `CTRow`, `CTCell`, `CTCellFormula`,
      `CTCol(s)`, `CTMergeCell(s)`, `CTSheetFormatPr`, `CTDimension`, `CTSheetView(s)`.
- [x] `sharedStrings.xml`: `CTSst`, `CTRst`, `CTRElt`, `CTRPrElt`.
- [x] `styles.xml`: `CTStylesheet`, `CTNumFmt(s)`, `CTFont(s)`, `CTFill(s)`+`CTPatternFill`,
      `CTBorder(s)`+`CTBorderPr`, `CTXf`+`CTCellXfs`/`CTCellStyleXfs`, `CTCellAlignment`, `CTColor`.
- [x] Enums `ST_*` (§6.4).
- **Aceite:** parse→write de cada parte de um `.xlsx` real produz XML estruturalmente equivalente
      (diff semântico); ordem de elementos conforme XSD.

## 8.4 — XSSF usermodel + model → **MILESTONE: ler+escrever XLSX**  · Tamanho: G · dep: 8.1–8.3 ✅ Concluído
**Porte fiel de `xssf/model` + `xssf/usermodel`.**
- [x] `xssf/model`: `SharedStringsTable` (dedup), `StylesTable` (fonts/fills/borders/numFmts/xfs),
      `ThemesTable` (mínimo p/ cores por tema).
- [x] `xssf/usermodel`: `XSSFWorkbook`, `XSSFSheet`, `XSSFRow`, `XSSFCell`, `XSSFCellStyle`,
      `XSSFFont`, `XSSFColor`, `XSSFDataFormat`, `XSSFRichTextString`, `XSSFRelation`,
      `XSSFCreationHelper`.
- [x] `WorkbookFactory.create(bytes)` (dispatch XLSX; XLS lança "não suportado ainda").
- [x] Fórmulas: armazenar string em `<f>` + `calcPr fullCalcOnLoad="1"` (sem avaliar).
- [x] Açúcar: `sheet['A1']`, `sheet.setValue`, `Range` básico.
- **🏁 MILESTONE MVP:** abrir `.xlsx` → editar valores/estilos/formatos → salvar `.xlsx` que abre
      no Excel/LibreOffice sem reparo. Testes de round-trip + abertura no `xlsx_editor`.

## 8.5 — Formatação de exibição (`DataFormatter`, `ss/format`)  · Tamanho: G · dep: 8.4 ✅ Concluído
**Porte de `ss/format` + `DataFormatter`; `xlsx_editor/numfmt` como acelerador.**
- [x] `DateUtil` de exibição, `BuiltinFormats` completos.
- [x] `CellFormat`, `CellNumberFormatter`, `CellDateFormatter`, `CellElapsedFormatter`,
      `CellGeneralFormatter`, `CellTextFormatter`, seções `pos;neg;zero;text`.
- [x] `DataFormatter.formatCellValue(cell)` → texto exibido.
- **Aceite:** bateria de format strings conhecidas (moeda, %, data, `[h]:mm`, frações) comparada
      com POI e com o `xlsx_editor/numfmt`.

## 8.6 — Desempenho: streaming write + read  · Tamanho: G · dep: 8.4 ✅ Concluído
**Ver [07-performance.md](07-performance.md). Porte de `xssf/streaming` + `eventusermodel`.**
- [x] `SXSSFWorkbook`/`Sheet`/`Row`/`Cell`, `SheetDataWriter`, `StreamingSheetWriter` (janela +
      spill via `TempStore`), `GZIPSheetDataWriter` (backend).
- [x] `Zip64Impl` p/ arquivos extremos.
- [x] `XSSFReader` + `XSSFSheetXMLHandler` + `ReadOnlySharedStringsTable` (leitura por eventos).
- [x] `tools/bench/` com os cenários de §7.6 + gate de regressão.
- **🏁 MILESTONE Perf:** gerar 500k linhas com memória < 80 MB; ler 1M linhas em O(1)/linha. Metas
      de §7.6 atingidas e registradas como baseline.

## 8.7 — Motor de fórmulas (em fatias)  · Tamanho: GG · dep: 8.4 ✅ Concluído (Fatia Inicial)
**Porte de `ss/formula`; `xlsx_editor/formula` como acelerador; POI como fonte de semântica.**
- [x] **7a** — parser (`FormulaParser`) + AST selado + `exprToFormula` (ler/escrever a **string** da fórmula).
- [x] **7b** — `FormulaEvaluator` / `XSSFFormulaEvaluator` + coerção de tipos, erros `#DIV/0!`/`#REF!`, memoização e suporte a fórmulas dependentes + ~30 funções essenciais.
- [x] **7c** — catálogo expandido com ~70 funções (Datas, Matemática Condicional, Texto, Lógica, `XLOOKUP`).
- **Aceite:** por fatia — 7a: round-trip de fórmulas string; 7b/7c: resultados iguais aos do POI
      numa suíte de fórmulas (incl. coerção de tipos e erros `#DIV/0!`/`#REF!`).

## 8.8 — Fidelidade de Round-Trip (Preservação de XML não modelado)  · Tamanho: M · dep: 8.4 ✅ Concluído
- [x] Preservação de atributos e elementos XML não modelados em `worksheet.xml` (`sheetViews`, `pageMargins`, `pageSetup`, `conditionalFormatting`, `dataValidations`, `drawing`, `tableParts`, `extLst`, etc.).
- [x] Preservação de atributos e elementos em `workbook.xml` (`bookViews`, `definedNames`, `extLst`, etc.).
- [x] Reserialização XML respeitando a ordenação XSD estrita conforme o esquema formal OOXML (SpreadsheetML).

## 8.9 — Desenhos, imagens e comentários (`XSSFDrawing` / `CommentsTable`)  · Tamanho: G · dep: 8.4 ✅ Concluído
- [x] Interfaces e usermodel: `Drawing`, `ClientAnchor`, `PictureData`, `Comment`.
- [x] `XSSFDrawing`/`XSSFPicture`/`XSSFClientAnchor` (DrawingML `xdr:wsDr` com imagens PNG/JPEG).
- [x] `CommentsTable`/`XSSFComment` (XML de comentários `/xl/comments{N}.xml` vinculados por célula).
- **Aceite:** inserir imagem PNG/JPEG e comentário; round-trip abre no Excel sem reparo.

## 8.10 — Legado `.xls` (POIFS/CFB + HSSF/BIFF)  · Tamanho: GG · dep: 8.1
**Ver [03-mapa-poi.md](03-mapa-poi.md).**
- [x] `common/io`: `LittleEndian(Input/Output)`, `BitField`, `StringUtil` BIFF completos.
- [x] `poifs`: `HeaderBlock`, `BATBlock`/FAT, DIFAT, mini-FAT/mini-stream, árvore de `Property`, `POIFSFileSystem`, `DocumentInputStream`.
- [ ] `hssf/record`: os ~134 records essenciais (BOF/EOF/BoundSheet/SST/LabelSST/Number/Formula/Row/Blank/Dimensions/Index/Font/Format/XF/Style/...), `RecordFactory`, `ContinueRecord`.
- [ ] `hssf/model`: `InternalWorkbook`/`InternalSheet`, `RecordOrderer`, `LinkTable`.
- [ ] `hssf/usermodel`: `HSSFWorkbook`/`Sheet`/`Row`/`Cell`/`CellStyle`/`Font`.
- **Aceite:** abrir `.xls` real e ler valores/estilos; criar `.xls` que abre no Excel.

## 8.10 — Criptografia (arquivos protegidos)  · Tamanho: G · dep: 8.2/8.9
- [ ] `common/crypto`: colher md5/sha256/hmac (`dpgsql`), rc4 (`tlslite`/`jsPDF`), aes (`tlslite`);
      **adicionar SHA-1 e SHA-512** (do fonte vendorizado de `package:crypto`).
- [ ] `poifs/crypt`: `EncryptionInfo`, `Decryptor`/`Encryptor` (agile/standard/binaryRC4/xor),
      `ChunkedCipher(In/Out)putStream`.
- **Aceite:** abrir XLSX/XLS protegido por senha conhecida; gravar protegido e reabrir.

## 8.11 — Extras opcionais  · dep: conforme
Formatação condicional, validação de dados, tabelas, pivot (leitura), XLSB (`xssf/binary`),
hyperlinks avançados, `hpsf` (document properties OLE2). Cada um acrescenta seus `CT*`/records sob
demanda.

## 8.12 — Depois do Excel: PowerPoint e Word (futuro)
Fora do escopo atual, mas a arquitetura reserva espaço (pacotes irmãos):
- **PowerPoint** (`.pptx`): `xslf` sobre o mesmo `ooxml/opc` + novos `CT*` de presentationml/drawingml.
- **Word** (`.docx`): `xwpf` sobre `ooxml/opc` + `CT*` de wordprocessingml.
- Legado `.ppt`/`.doc` (`hslf`/`hwpf`) reaproveitam `poifs` da Fase 9.

## Sequenciamento visual

```
8.0 ─► 8.1 ─┬─► 8.2 ─► 8.3 ─► 8.4 (🏁 MVP) ─┬─► 8.5
            │                                 ├─► 8.6 (🏁 Perf)
            │                                 ├─► 8.7 (fórmulas)
            │                                 ├─► 8.8 (fidelidade round-trip)
            │                                 └─► 8.9 (desenhos)
            └─────────────────► 8.10 (.xls) ─► 8.11 (cripto)
8.4 ───────────────────────────────────────────► 8.12 (PPT/Word, futuro)
```

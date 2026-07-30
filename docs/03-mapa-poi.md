# 03 — Mapa das Camadas do POI e Estratégia de Fidelidade

Base analisada: `referencias/poi` (Java). Módulos `poi/` (core + HSSF/BIFF) e `poi-ooxml/`
(OOXML/XLSX). Ordem de dependência: `util` → `common` → `poifs`(+`ddf`) → `ss` →
`hssf` | `openxml4j` → `xssf`.

## 3.1 Tabela-mestre de camadas

| Camada POI | LOC (main) | Complexidade de porte | Obrigatória p/ XLSX MVP | Fase |
|---|---:|---|:---:|:---:|
| `util` (LittleEndian, BitField, StringUtil, IOUtils, LocaleUtil) | 11.063 | Baixa (subconjunto) | Parcial | 1 |
| `common` (interfaces/enums leves) | 1.381 | Baixa | Parcial | 1 |
| `ss/usermodel` + `ss/util` (CellReference, ranges, DateUtil, BuiltinFormats) | ⊂ 21.738 | Baixa-média | **Sim** | 1 |
| `openxml4j`/OPC (ZipPackage, PackagePart, rels, content-types) | 11.682 | Média | **Sim** | 2 |
| **Substituto do XMLBeans** (modelo `CT*` à mão) | — (gerado no POI) | **Alta (volume)** | **Sim (subconjunto)** | 3 |
| `xssf/model` + `xssf/usermodel` | ⊂ 49.220 | Média (lógica fina) | **Sim** | 4 |
| `ss/format` + `DataFormatter` | ⊂ 21.738 | Alta | Não (opcional) | 5 |
| `xssf/streaming` (SXSSF) + `eventusermodel` | ⊂ 49.220 | Média | Não (mas alvo de perf) | 6 |
| `ss/formula` (motor: parser, ptg/, eval/, 157 funções) | ⊂ 21.738 (346 arq.) | **Muito alta** | Não (recálculo no Excel) | 7 |
| `ddf` (Escher) | 6.801 | Média-alta | Não | 8 |
| `poifs` (OLE2/CFB) | 18.632 | **Alta** | Não (só .xls / cifrado) | 9 |
| `hssf` (.xls BIFF8, 154 records) | 77.487 | **Alta** | Não | 9 |
| `poifs/crypt` (criptografia) | ⊂ 18.632 | Alta | Não | 10 |
| `hpsf` (document properties OLE2) | 9.217 | Média | Não | 9+ |

## 3.2 Caminho mínimo para "ler+escrever um XLSX simples"

Um XLSX de células com números/strings/datas/booleanos + estilos básicos **não usa** `poifs`,
`hssf`, `ddf`, `crypt`, nem o motor de fórmulas. Conjunto mínimo (Fases 1–4):

1. **`common/`**: ZIP + XML (copiados) + `StringUtil`/`IOUtils` mínimos + `LocaleUtil`.
   *(LittleEndian só é necessário quando fizermos HSSF/.xls.)*
2. **`ooxml/opc`**: `OPCPackage`/`ZipPackage`, `PackagePart`, `PackageRelationship`(Collection),
   `ContentTypeManager`, `PackagingURIHelper`.
3. **`ooxml/schema`** (à mão): `CTWorkbook`+`CTSheet`, `CTWorksheet`/`CTSheetData`/`CTRow`/`CTCell`/
   `CTCellFormula`, `CTSst`/`CTRst`, `CTStylesheet` (`numFmts`/`fonts`/`fills`/`borders`/`cellXfs`),
   `[Content_Types].xml`, `_rels/.rels`, `xl/_rels/workbook.xml.rels`.
4. **`ss/util`** (`CellReference`, `CellRangeAddress`) + **`ss/usermodel`** interfaces + `DateUtil`
   + `BuiltinFormats`.
5. **`xssf/model`** (`SharedStringsTable`, `StylesTable`) + **`xssf/usermodel`** (`XSSFWorkbook`,
   `XSSFSheet`, `XSSFRow`, `XSSFCell`, `XSSFCellStyle`, `XSSFFont`, `XSSFDataFormat`,
   `XSSFRichTextString`).

Fórmulas no MVP: emitir a string em `<f>` + `calcPr fullCalcOnLoad="1"`. Formatação de exibição
(`DataFormatter`): opcional.

## 3.3 Onde o POI depende de "código de graça" (Java) que precisamos reconstruir

| Dependência Java/gerada | Uso no POI | Substituição em Dart | Fase |
|---|---|---|---|
| **XMLBeans / ooxml-schemas** (classes `CT*`/`ST*` geradas de XSD) | **todo o XSSF** e `POIXMLDocumentPart`/`POIXMLTypeLoader` | **modelo tipado à mão** + (de)serialização com nosso XML. Ver [06](06-ooxml-schema.md) | 3 |
| `java.util.zip` / Commons Compress (inclui ZIP64) | container do XLSX (16 pontos no `openxml4j`), SXSSF | **copiar ZIP do `xlsx_editor`**; ZIP64 a acrescentar p/ >65k entradas / >4GB | 2, 6 |
| XML (SAX/DOM/StAX + parser do XMLBeans) | `.rels`, `[Content_Types].xml`, todas as partes | **copiar XML do `xlsx_editor`** (SAX+DOM+serializer) | 2 |
| `javax.crypto` / segurança | `poifs/crypt` (agile/standard/binaryRC4/cryptoAPI/xor, AES/RC4, hashes), assinatura | **cripto colhida** (md5/sha1/sha256/sha512/hmac/aes/rc4) — falta SHA-1/512 | 10 |
| `java.text` (DecimalFormat/SimpleDateFormat) | `DataFormatter`, `ss/format/*` | reimplementar sobre `dart:core`; sem `intl` (não é puro do core, mas é opcional) | 5 |
| **AWT** (`FontMetrics`, `EscherGraphics`) | autosize de coluna, render de shapes | **aproximar** por tabela de larguras de fonte; autosize vira heurística | 5/8 |
| `java.nio` (mmap/`FileBackedDataSource`) + temp files | `poifs`, partes OPC em disco, `SXSSF` | `common/store` (`TempStore`) — `dart:io` no backend, memória na web | 2/6/9 |

## 3.4 O subsistema mais complexo: `ss/formula` (para a Fase 7)

346 arquivos; um **compilador + VM de planilha com cache de dependências**. Três estágios:

1. **Parser** (`FormulaParser`, recursive-descent) — string → `ParseNode` → array de `Ptg` (RPN).
   `OperandClassTransformer` ajusta classes ref/value/array (crítico p/ codificação BIFF).
2. **Ptg** (`ptg/`, 68 arquivos) — tokens: operandos (`NumberPtg`, `StringPtg`, `RefPtg`,
   `AreaPtg`, `Ref3DPxg`, …), operadores (`AddPtg`, `ConcatPtg`, comparações…), função
   (`FuncPtg`, `FuncVarPtg`), controle BIFF (`AttrPtg`, `ExpPtg`, `MemFunc`). **No XSSF a fórmula
   é string** — a serialização binária Ptg só é necessária para HSSF e fórmulas compartilhadas.
3. **Avaliação** (`WorkbookEvaluator` + `eval/` + `functions/`) — VM de pilha sobre RPN com cache
   (`EvaluationCache`, `CellCacheEntry`). Desacoplada do formato via interfaces
   `EvaluationWorkbook`/`Sheet`/`Cell`.

**Estratégia de fatiamento** (ver [08-roadmap.md](08-roadmap.md) Fase 7):
- 7a: parser + Ptgs de operando/operador básicos + `FormulaRenderer` (ler/escrever a **string** da
  fórmula sem avaliar) — desbloqueia edição de fórmulas.
- 7b: `WorkbookEvaluator` + `eval/` + as ~20–30 funções mais usadas (SUM, IF, VLOOKUP,
  INDEX/MATCH, texto, data).
- 7c: restante das 157 funções + cache incremental + `FormulaShifter`/`SharedFormula`.

> Para muitos casos reais, **não avaliar** (deixar o Excel recalcular ao abrir) elimina ~80% deste
> subsistema. O `xlsx_editor` já tem um motor de fórmulas próprio (tokenizer/parser/AST/evaluator,
> ~1.700 LOC) que serve de **acelerador** para 7a/7b — mas a fonte de verdade para semântica de
> funções e coerção de tipos é o POI (`OperandResolver`, `functions/`).

## 3.5 Estratégia de fidelidade (como "manter-se fiel ao POI para evitar bugs")

**Regra por camada:**

- **Semântica de Excel** (`ss`, `xssf`, `hssf`, `poifs`, `ddf`, records BIFF, Ptg, funções) →
  **porte fiel, classe-a-classe**. Cada arquivo Dart leva um cabeçalho apontando a classe POI de
  origem. Preservar:
  - **DateUtil** — bug do ano bissexto 1900, base 1904, frações de dia, arredondamento.
  - **StringUtil** — compressão de strings BIFF (Latin1 1-byte vs UTF-16LE 2-byte, bit de flag).
  - **Ordem canônica de records** (HSSF `RecordOrderer`) — o Excel é rígido; erro = arquivo
    corrompido.
  - **`ContinueRecord`** — fragmentação de records > 8224 bytes (SST).
  - **Coerção de tipos em fórmulas** (`OperandResolver`) — regras exatas do Excel.
  - **Renderização de double** (`ss/util` `NumberToTextConverter`/`IEEEDouble`) — paridade
    numérica exata; portar quando precisar de fidelidade de texto de número.
- **Infra** (ZIP, XML, binário, cripto) → **reúso** do código Dart existente; a semântica de Excel
  não vive aqui. Ver [04-reuso-codigo.md](04-reuso-codigo.md).
- **`xlsx_editor` como oráculo** — onde ele já implementa um comportamento POI-equivalente
  corretamente, adaptamos para a classe POI-shaped e usamos seus testes como validação cruzada;
  **não** adotamos a estrutura dele como arquitetura.

**Mecanismo de verificação:** gerar fixtures com o **POI real** (pequenos programas Java em
`tools/poi-fixtures/`) e/ou com o Excel, e comparar byte-a-byte (quando determinístico) ou
semanticamente (parse dos dois lados e diff do modelo). Ver [09-testes-e-fidelidade.md](09-testes-e-fidelidade.md).

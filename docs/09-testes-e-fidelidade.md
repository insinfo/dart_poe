# 09 — Testes, Fidelidade e CI

Objetivo: **provar** que `poe` é fiel ao POI e que as saídas abrem no Excel, com gates
automatizados que impedem regressão de pureza, camadas e desempenho.

## 9.1 Pirâmide de testes

1. **Unidade (por classe portada)** — cada classe de semântica (`CellReference`, `DateUtil`,
   `StringUtil`, `StylesTable`, `XSSFCell`, cada `Ptg`, cada função de fórmula) tem testes que
   **espelham os testes JUnit do POI**. O POI tem uma suíte enorme em
   `referencias/poi/**/src/test`; portar os casos relevantes é a forma mais barata de herdar
   fidelidade.
2. **Round-trip** — `bytes → parse → write → bytes'`; reparse de `bytes'` deve dar modelo
   equivalente. E `modelo → write → parse` deve reproduzir o modelo.
3. **Cross-check com oráculos:**
   - **POI real** (ver §9.3) — gera fixtures e valida saídas.
   - **`xlsx_editor`** — abrir com o leitor dele o que `poe` escreve, e vice-versa.
   - **LibreOffice headless** (`soffice --convert-to`) — abrir sem "reparo" = arquivo válido.
4. **Propriedade/fuzz** — gerar planilhas aleatórias (linhas/colunas/tipos/estilos), round-trip e
   comparar. O POI tem `poi-fuzz`; reaproveitar a ideia.
5. **Benchmark/regressão** — cenários de [07-performance.md](07-performance.md) §7.6 com gate de
   ±20%.

## 9.2 Estratégia de fidelidade (verificação concreta)

- Cada arquivo portado: cabeçalho `// port of org.apache.poi.<pkg>.<Class>` + link do teste POI
  correspondente. Um script `tools/coverage_vs_poi.dart` lista classes POI-alvo e marca
  portada/testada — mede progresso de paridade.
- **Casos de borda obrigatórios** (regressões clássicas do POI a cobrir explicitamente):
  - `DateUtil`: 1900-02-29 (dia falso), limites 1899-12-31, base 1904, frações de dia,
    arredondamento de segundos.
  - `StringUtil`: strings comprimidas (Latin1) vs não (UTF-16LE), surrogates, `xml:space`.
  - Shared strings: dedup, índices, rich runs.
  - `styles.xml`: `cellStyleXfs` vs `cellXfs`, `applyFont/applyFill/...`, cor por
    theme+tint vs rgb vs indexed.
  - XML: escaping (`& < > " '`), `xml:space="preserve"`, encoding UTF-8/BOM.
  - Ordem de elementos conforme XSD (Excel rejeita ordem errada em várias partes).
  - (Fase 9) ordem canônica de records BIFF, `ContinueRecord` > 8224 bytes.

## 9.3 Geração de fixtures com o POI real

Em `tools/poi-fixtures/` (fora de `lib/`, só para gerar dados de teste — **não** é dependência da
lib):
- Pequenos programas Java que usam o POI de `referencias/poi` para **gerar** `.xlsx` de referência
  (valores, estilos, fórmulas, datas, rich text) e **dumpar** o modelo esperado em JSON.
- `poe` lê o `.xlsx` e compara seu modelo com o JSON esperado → prova de **leitura fiel**.
- `poe` escreve um `.xlsx` a partir do mesmo modelo; um programa POI o lê e dumpa → compara com o
  esperado → prova de **escrita fiel**.
- Fixtures versionados em `test/fixtures/` (binários pequenos). `test-data/` do próprio POI
  (`referencias/poi/test-data`) é uma fonte rica de `.xlsx`/`.xls` reais para leitura.

## 9.4 Gates de CI (bloqueiam merge)

| Gate | Ferramenta | Reprova quando |
|---|---|---|
| **Pureza** | `tools/check_purity.dart` | núcleo importa `package:*`, `dart:io`, `dart:html`, `package:web` |
| **Camadas** | `tools/check_layering.dart` | import viola a matriz de [02-arquitetura.md](02-arquitetura.md) §2.3 |
| **Multi-plataforma** | `dart compile js` (web) + `dart test -p vm,chrome` | não compila/testa em web **e** VM |
| **Testes** | `dart test` | qualquer falha |
| **Round-trip** | suíte dedicada | modelo não equivalente após ciclo |
| **Schema-valid** | validação vs XSD (`test/fixtures/schema`) | saída não valida no schema |
| **Análise** | `dart analyze --fatal-infos` | qualquer aviso |
| **Formatação** | `dart format --set-exit-if-changed` | código não formatado |
| **Benchmark** | `tools/bench` | cenário piora > 20% vs baseline |

## 9.5 Estrutura de testes

```
test/
  common/        zip_test.dart  xml_test.dart  io_test.dart  temp_store_test.dart
  ss/            cell_reference_test.dart  date_util_test.dart  builtin_formats_test.dart
  ooxml/         opc_test.dart  content_types_test.dart  schema_roundtrip_test.dart
  xssf/          workbook_read_test.dart  workbook_write_test.dart  styles_test.dart
                 shared_strings_test.dart  roundtrip_test.dart
  streaming/     sxssf_write_test.dart  xssf_reader_test.dart
  formula/       parser_test.dart  eval_test.dart  functions/*_test.dart
  fidelity/      vs_poi_read_test.dart  vs_poi_write_test.dart  vs_xlsx_editor_test.dart
  fixtures/      *.xlsx  *.xls  expected/*.json  schema/*.xsd
tools/
  check_purity.dart  check_layering.dart  coverage_vs_poi.dart
  bench/  poi-fixtures/
```

## 9.6 Multiplataforma como teste de primeira classe

Como o alvo é web+backend+Flutter, o CI **compila e testa em VM e em Chrome**. Testes que exercitam
`TempStore` rodam nas duas variantes (memória na web; disco na VM). Um teste específico garante que
`import 'package:poe/poe.dart'` **compila para JS** (nenhum `dart:io` vazou para o núcleo).

# poe — Plano de Migração do Apache POI para Dart Puro

> **poe** = *POI Excel*. Biblioteca Dart **pura** (zero dependências do pub.dev) para
> **ler e escrever planilhas Excel** (XLSX primeiro; XLS/BIFF depois), reimplementando o
> Apache POI do zero, com **alto desempenho para planilhas grandes (5.000+ linhas)** e
> **portabilidade total**: Dart Web, Dart no backend, Flutter e AngularDart.

Este diretório contém o **plano de engenharia completo**. Leia na ordem:

| # | Documento | Assunto |
|---|-----------|---------|
| 00 | [01-visao-e-escopo.md](01-visao-e-escopo.md) | Visão, objetivos, não-objetivos, alvos de portabilidade, princípios inegociáveis |
| 01 | [02-arquitetura.md](02-arquitetura.md) | Arquitetura em camadas, estrutura de `lib/`, grafo de dependências, fronteiras de módulo |
| 02 | [03-mapa-poi.md](03-mapa-poi.md) | Mapa camada-a-camada do POI, complexidade de porte, estratégia de fidelidade, caminho mínimo |
| 03 | [04-reuso-codigo.md](04-reuso-codigo.md) | Inventário do que copiar dos seus projetos Dart, regras de pureza, plano de "colheita" |
| 04 | [05-modelo-e-api.md](05-modelo-e-api.md) | Desenho da API pública (Workbook/Sheet/Row/Cell, `CellValue` selado, pool de estilos, A1, Range) |
| 05 | [06-ooxml-schema.md](06-ooxml-schema.md) | **O maior risco**: o substituto do XMLBeans — modelo tipado `CT*` escrito à mão |
| 06 | [07-performance.md](07-performance.md) | Estratégia para planilhas grandes: streaming de leitura/escrita, armazenamento esparso, benchmarks |
| 07 | [08-roadmap.md](08-roadmap.md) | Roadmap em fases, milestones, tarefas, critérios de aceite, dimensionamento |
| 08 | [09-testes-e-fidelidade.md](09-testes-e-fidelidade.md) | Estratégia de testes, fixtures, round-trip, cross-check contra POI/Excel, CI |
| 09 | [10-riscos.md](10-riscos.md) | Riscos e mitigações |

---

## Resumo executivo

### O ponto de partida é muito melhor do que "zero"

Apesar do pedido "tudo do zero", a exploração revelou que **~11.400 linhas de Dart puro já
existem e funcionam** no seu projeto [`xlsx_editor`](../../xlsx_editor): um stack completo de
**ZIP/DEFLATE** (leitura+escrita), **XML** (SAX+DOM+serializer), modelo de workbook, motor de
fórmulas, formatação numérica e um **leitor/escritor XLSX funcional** — tudo sem nenhuma
dependência do pub.dev. Isso elimina o trabalho mais arriscado de "infraestrutura" (compressão
e XML robustos) e permite focar na **semântica do Excel**.

### Princípio central: **infra reutilizada, semântica portada com fidelidade**

Para atender ao seu requisito de *"manter-se fiel ao POI original para evitar bugs"* sem
desperdiçar o código pronto:

- **Infraestrutura** (ZIP, XML, I/O binário little-endian, criptografia) → **copiada** dos seus
  projetos Dart (principalmente `xlsx_editor`, `dpgsql`, `tlslite`, `jsPDF`). É plumbing sem
  semântica de Excel; a fonte não importa desde que seja pura e correta.
- **Semântica do Excel** (modelo `ss`, `CellReference`, `DateUtil`, `StylesTable`,
  `SharedStringsTable`, usermodel do XSSF, records BIFF, motor de fórmulas) → **portada
  fielmente do POI**, classe a classe, preservando algoritmos e casos de borda (bug do ano
  bissexto 1900, compressão de strings BIFF, ordem canônica de records, coerção de tipos em
  fórmulas). O `xlsx_editor` entra aqui como **acelerador e oráculo de validação**, não como a
  estrutura.

### Escopo priorizado (decisão do usuário: **Excel primeiro, desempenho em planilhas grandes**)

1. **XLSX** (ler + escrever) — foco absoluto. É ZIP + XML; não precisa de OLE2/CFB.
2. **Desempenho para 5.000+ linhas** — streaming de escrita (estilo SXSSF) e leitura por eventos
   (estilo `XSSFReader`), com armazenamento esparso e pool de estilos por ID. Ver
   [07-performance.md](07-performance.md).
3. **XLS (.xls, BIFF8)** — fase posterior, opcional (exige portar POIFS/CFB + records BIFF).
4. **Word/PowerPoint/Outlook/Visio** — fora de escopo por ora pois depois implementar PowerPoint e Word; a arquitetura deixa espaço.

### O maior risco técnico

O POI recebe "de graça" do **XMLBeans** milhares de classes tipadas (`CTWorkbook`, `CTWorksheet`,
`CTCell`, `CTStylesheet`, …) geradas dos XSD do ECMA-376. **Não há XMLBeans em Dart.** Adotamos uma
**abordagem híbrida**: **escrever à mão** um modelo tipado para o subconjunto "quente" (algumas
dezenas de `CT*` para células+estilos) no MVP e, quando o inventário crescer (drawingml/chartml/
pivot) ou passar de ~60–80 tipos, **construir um gerador XSD → Dart** (um "XMLBeans-lite" em
`tools/xsdgen/`) que emite as classes no mesmo formato. Detalhado em
[06-ooxml-schema.md](06-ooxml-schema.md) — é o item que mais consome esforço no projeto.

### Números de referência (do código-fonte analisado)

- Apache POI (Java, apenas `main` de `poi` + `poi-ooxml`): **~352.000 LOC**.
- Pacotes-chave: `hssf` 77,5k · `xssf` 49,2k · `ss` 21,7k · `poifs` 18,6k · `openxml4j` 11,7k · `util` 11k · `ddf` 6,8k.
- Motor de fórmulas: **346 arquivos, 157 funções built-in**. Records BIFF: **154**.
- Núcleo puro já pronto no `xlsx_editor`: **~11.400 LOC** (zip 5,6k · xml 1k · fórmula 1,7k · numfmt 1,2k · xlsx 1,2k · modelo 0,6k).

> Ver [08-roadmap.md](08-roadmap.md) para o caminho fase-a-fase até o primeiro
> "abrir → editar células/estilos → salvar" e daí até paridade com o POI.

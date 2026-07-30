// port of org.apache.poi.ss.usermodel.CellType
library;

/// Tipo de uma celula (espelha CellType do POI).
enum CellType {
  /// Celula em branco.
  blank,

  /// Numero (inclui datas, armazenadas como serial).
  numeric,

  /// Texto (string / shared string).
  string,

  /// Formula (o tipo do valor em cache e separado).
  formula,

  /// Booleano.
  boolean,

  /// Erro (ex.: #DIV/0!).
  error,
}

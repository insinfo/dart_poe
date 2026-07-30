// Pequenas extensoes de Iterable (equivalentes puros ao package:collection,
// que nao pode ser usado — zero dependencias).
library;

extension FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull {
    final it = iterator;
    return it.moveNext() ? it.current : null;
  }
}

// Formatacao de double para texto em XML de planilha (valor de <v>).
// Evita notacao cientifica para inteiros tipicos; usa a repr. curta do Dart.
library;

String xmlNum(double v) {
  if (v == v.roundToDouble() && v.abs() < 1e15) {
    return v.toInt().toString();
  }
  return v.toString();
}

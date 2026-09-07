// Pure Dart RC4 (Alleged RC4 / ARC4)
library;

import 'dart:typed_data';

class RC4 {
  final Uint8List _state = Uint8List.fromList(List<int>.generate(256, (i) => i));
  int _i = 0;
  int _j = 0;

  RC4(List<int> keyBytes) {
    if (keyBytes.isEmpty) {
      throw ArgumentError('Chave RC4 nao pode ser vazia');
    }
    var j = 0;
    for (var i = 0; i < 256; i++) {
      j = (j + _state[i] + keyBytes[i % keyBytes.length]) & 0xFF;
      final tmp = _state[i];
      _state[i] = _state[j];
      _state[j] = tmp;
    }
    _i = 0;
    _j = 0;
  }

  Uint8List process(List<int> input) {
    final output = Uint8List.fromList(input);
    final s = _state;
    var i = _i;
    var j = _j;
    for (var idx = 0; idx < output.length; idx++) {
      i = (i + 1) & 0xFF;
      j = (j + s[i]) & 0xFF;
      final tmp = s[i];
      s[i] = s[j];
      s[j] = tmp;
      final t = (s[i] + s[j]) & 0xFF;
      output[idx] ^= s[t];
    }
    _i = i;
    _j = j;
    return output;
  }

  Uint8List encrypt(List<int> plaintext) => process(plaintext);
  Uint8List decrypt(List<int> ciphertext) => process(ciphertext);
}

import 'dart:convert';
import 'dart:typed_data';

String toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

Uint8List fromHex(String hex) {
  final out = Uint8List(hex.length ~/ 2);
  for (var i = 0; i < out.length; i++) {
    out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
  }
  return out;
}

String toB64Url(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

Uint8List fromB64Url(String s) =>
    base64Url.decode(s.padRight((s.length + 3) ~/ 4 * 4, '='));

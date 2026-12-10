import 'dart:convert';

/// Encodes [value] as JSON with object keys sorted recursively, so the same
/// logical value always produces the same bytes on every phone. Event ids and
/// signatures are computed over this form.
String canonicalJson(Object? value) => jsonEncode(_sort(value));

Object? _sort(Object? v) {
  if (v is Map) {
    final keys = v.keys.map((k) => k as String).toList()..sort();
    return {for (final k in keys) k: _sort(v[k])};
  }
  if (v is List) return v.map(_sort).toList();
  return v;
}

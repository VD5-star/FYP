import 'dart:convert';

import 'seal.dart';
import 'store.dart';

String packBackup(Store store) {
  final String key = Seal.newKey();
  return jsonEncode(<String, Object?>{
    'v': 1,
    'at': DateTime.now().toUtc().toIso8601String(),
    'key': key,
    'data': Seal(key).close(jsonEncode(store.exportAll())),
  });
}

bool unpackBackup(Store store, String text) {
  try {
    final Map<String, Object?> j = (jsonDecode(text) as Map).cast<String, Object?>();
    final String key = j['key']! as String;
    final Object? files = jsonDecode(Seal(key).open(j['data']! as String));
    if (files is! Map) return false;
    store.importAll(files.cast<String, String>());
    return true;
  } catch (_) {
    return false;
  }
}

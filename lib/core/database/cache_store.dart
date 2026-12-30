import 'dart:convert';

import 'package:sqflite/sqflite.dart';

class CachedJson {
  const CachedJson(this.json, this.fetchedAt);

  final Map<String, dynamic> json;

  /// UTC. Shown as "last updated" when offline.
  final DateTime fetchedAt;
}

/// Keeps the latest copy of API responses that are a single document.
class CacheStore {
  const CacheStore(this._db);

  final Database _db;

  Future<void> save(
    String key,
    Map<String, dynamic> json, {
    required DateTime fetchedAt,
  }) => _db.insert('cache_entries', {
    'key': key,
    'json': jsonEncode(json),
    'fetched_at': fetchedAt.toUtc().toIso8601String(),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<CachedJson?> read(String key) async {
    final rows = await _db.query(
      'cache_entries',
      where: 'key = ?',
      whereArgs: [key],
    );
    if (rows.isEmpty) return null;
    return CachedJson(
      jsonDecode(rows.single['json']! as String) as Map<String, dynamic>,
      DateTime.parse(rows.single['fetched_at']! as String),
    );
  }
}

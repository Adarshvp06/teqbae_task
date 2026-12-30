import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:teqbae_task/core/database/app_database.dart';

/// A real SQLite file, so tests can close it and open it again like the app.
class TestDatabase {
  TestDatabase._(this._path);

  static Future<TestDatabase> create() async {
    final directory = await Directory.systemTemp.createTemp('teqbae_test_');
    final test = TestDatabase._(p.join(directory.path, 'app.db'));
    await test.reopen();
    addTearDown(() async {
      await test.db.close();
      await directory.delete(recursive: true);
    });
    return test;
  }

  final String _path;
  Database? _db;

  Database get db => _db!;

  Future<void> reopen() async {
    await _db?.close();
    _db = await openAppDatabase(factory: databaseFactoryFfi, path: _path);
  }
}

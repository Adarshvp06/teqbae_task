import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'cache_store.dart';

/// Opened in `main` before the app starts, so the rest of the code can use it
/// without waiting.
final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('Override databaseProvider in main().'),
);

final cacheStoreProvider = Provider<CacheStore>(
  (ref) => CacheStore(ref.watch(databaseProvider)),
);

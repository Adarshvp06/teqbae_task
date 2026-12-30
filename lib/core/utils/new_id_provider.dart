import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// Creates the unique IDs that make retries safe. Tests replace it.
final newIdProvider = Provider<String Function()>((ref) => const Uuid().v4);

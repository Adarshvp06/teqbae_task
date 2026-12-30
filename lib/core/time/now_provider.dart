import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The current time. Tests replace it with a fixed one.
final nowProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Runs async actions one at a time, in the order they were requested.
class Mutex {
  Future<void> _last = Future.value();

  Future<T> run<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    // A failed action must not block the ones waiting behind it.
    _last = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

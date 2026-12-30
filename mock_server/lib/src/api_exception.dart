/// Thrown by the rules and turned into the one error format every endpoint
/// uses: `{"error": {"code", "message", "fields"}}`.
class ApiException implements Exception {
  const ApiException(
    this.status,
    this.code,
    this.message, {
    this.fields = const {},
  });

  final int status;
  final String code;
  final String message;
  final Map<String, String> fields;

  Map<String, Object> toJson() => {
    'error': {'code': code, 'message': message, 'fields': fields},
  };
}

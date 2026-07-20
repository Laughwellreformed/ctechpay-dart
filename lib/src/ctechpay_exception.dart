class CtechPayException implements Exception {
  const CtechPayException(this.message, {this.statusCode, this.response});

  final String message;
  final int? statusCode;
  final Object? response;

  @override
  String toString() => 'CtechPayException: $message';
}

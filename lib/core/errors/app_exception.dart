/// Excepción base para errores controlados de la aplicación.
class AppException implements Exception {
  const AppException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? 'AppException: $message' : 'AppException: $message ($cause)';
}

/// Excepción específica para fallos en la capa de base de datos local.
class AppDatabaseException extends AppException {
  const AppDatabaseException(super.message, {super.cause});

  @override
  String toString() => cause == null
      ? 'AppDatabaseException: $message'
      : 'AppDatabaseException: $message ($cause)';
}

/// Excepción específica para validaciones de negocio o formato de entrada.
class AppValidationException extends AppException {
  const AppValidationException(super.message, {super.cause});

  @override
  String toString() => cause == null
      ? 'AppValidationException: $message'
      : 'AppValidationException: $message ($cause)';
}

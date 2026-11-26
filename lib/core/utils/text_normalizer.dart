import '../errors/app_exception.dart';

/// Utilidades de limpieza y normalización de textos provenientes de archivos externos.
abstract final class TextNormalizer {
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');
  static final RegExp _trailingZeroDecimalRegex = RegExp(r'\.0+$');

  /// Elimina espacios al inicio/final y colapsa múltiples espacios internos a uno solo.
  static String normalizeName(String value) {
    return value.trim().replaceAll(_multiSpaceRegex, ' ');
  }

  /// Limpia una cédula y valida que contenga únicamente dígitos.
  static String normalizeCedula(String value) {
    var cleaned = value.trim().replaceAll(_multiSpaceRegex, '');
    cleaned = cleaned.replaceFirst(_trailingZeroDecimalRegex, '');
    if (cleaned.isEmpty || !_digitsOnlyRegex.hasMatch(cleaned)) {
      throw AppException(
        'Cédula inválida: "$value". Se esperaban únicamente dígitos.',
      );
    }
    return cleaned;
  }
}

import 'cedula_ocr_parser.dart';

/// Analiza lecturas enviadas por un lector USB 2D o decodificadas desde PDF417/QR.
///
/// Soporta tramas de PDF417 de cédula colombiana clásica, MRZ/QR de cédula
/// digital y lecturas mixtas que finalizan con `Enter`.
abstract final class LectorCedulaParser {
  static final RegExp _manualOnlyRegex = RegExp(r'^[\d.\s]+$');
  static final RegExp _digitsInsideRegex = RegExp(r'\d');
  static final RegExp _controlCharsRegex = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _explicitPdf417Regex = RegExp(r'CC_PDF417:(\d{7,10})');
  static final RegExp _pdf417CedulaRegex = RegExp(
    r'(\d{7,10})\s*(?=[A-ZÑÁÉÍÓÚ]{2,})',
  );
  static final RegExp _leadingZerosRegex = RegExp(r'^0+');

  /// Determina si [rawInput] corresponde a una trama de lector/código y no a digitación manual.
  static bool esPayloadLector(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return false;
    }
    if (_manualOnlyRegex.hasMatch(trimmed)) {
      return false;
    }
    return _digitsInsideRegex.hasMatch(trimmed);
  }

  /// Extrae posibles cédulas (6 a 11 dígitos) desde la lectura cruda del código o escáner.
  static List<String> extraerCandidatos(String rawPayload) {
    final cleaned = rawPayload.replaceAll(_controlCharsRegex, ' ').trim();
    if (cleaned.isEmpty) {
      return const [];
    }

    final prioritized = <String>[];

    for (final match in _explicitPdf417Regex.allMatches(cleaned)) {
      final rawDigits = match.group(1);
      if (rawDigits != null) {
        _addNormalizedVariants(prioritized, rawDigits);
      }
    }

    for (final match in _pdf417CedulaRegex.allMatches(cleaned)) {
      final rawDigits = match.group(1);
      if (rawDigits != null) {
        _addNormalizedVariants(prioritized, rawDigits);
      }
    }

    final fallbackCandidates = CedulaOcrParser.extraerCandidatos(cleaned);
    for (final candidate in fallbackCandidates) {
      _addNormalizedVariants(prioritized, candidate);
    }

    final seen = <String>{};
    return prioritized.where(seen.add).toList();
  }

  static void _addNormalizedVariants(List<String> target, String digits) {
    final trimmed = digits.replaceFirst(_leadingZerosRegex, '');
    if (trimmed.length >= 6 && trimmed.length <= 11) {
      target.add(trimmed);
    }
    if (digits.length >= 6 && digits.length <= 11 && digits != trimmed) {
      target.add(digits);
    }
  }
}

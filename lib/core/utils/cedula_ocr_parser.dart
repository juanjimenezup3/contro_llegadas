/// Extrae posibles números de cédula colombiana desde texto reconocido por OCR.
abstract final class CedulaOcrParser {
  static final RegExp _candidateRegex = RegExp(r'\b\d(?:[\d. ]{4,16}\d)?\b');
  static final RegExp _reverseLineRegex = RegExp(
    r'-[MF]-(\d{6,11})-',
    caseSensitive: false,
  );
  static final RegExp _separatorRegex = RegExp(r'[.\s]');
  static final RegExp _keywordRegex = RegExp(
    r'(NUMERO|NÚMERO|NUIP|C\.?\s*C\.?|CEDULA|CÉDULA|IDENTIFICACION|IDENTIFICACIÓN)',
    caseSensitive: false,
  );

  /// Retorna candidatos numéricos únicos (6 a 11 dígitos) ordenados por prioridad.
  static List<String> extraerCandidatos(String rawText) {
    if (rawText.trim().isEmpty) {
      return const [];
    }

    final reverseLineMatches = <String>[];
    for (final match in _reverseLineRegex.allMatches(rawText)) {
      final digits = match.group(1);
      if (digits != null && digits.length >= 6 && digits.length <= 11) {
        reverseLineMatches.add(digits);
      }
    }

    final prioritized = <String>[];
    final regular = <String>[];

    for (final match in _candidateRegex.allMatches(rawText)) {
      final rawMatch = match.group(0) ?? '';
      final digits = rawMatch.replaceAll(_separatorRegex, '');
      if (digits.length < 6 || digits.length > 11) {
        continue;
      }

      final contextStart = match.start >= 32 ? match.start - 32 : 0;
      final precedingContext = rawText.substring(contextStart, match.start);
      if (_keywordRegex.hasMatch(precedingContext)) {
        prioritized.add(digits);
      } else {
        regular.add(digits);
      }
    }

    final seen = <String>{};
    final ordered = <String>[];
    for (final candidate in [
      ...reverseLineMatches,
      ...prioritized,
      ...regular,
    ]) {
      if (seen.add(candidate)) {
        ordered.add(candidate);
      }
    }
    return ordered;
  }
}

import 'package:control_llegadas/core/errors/app_exception.dart';
import 'package:control_llegadas/core/utils/text_normalizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextNormalizer', () {
    test('normaliza nombres eliminando espacios iniciales, finales y múltiples', () {
      expect(
        TextNormalizer.normalizeName('  ALVAREZ ALVAREZ  MARTHA ELENA  '),
        equals('ALVAREZ ALVAREZ MARTHA ELENA'),
      );
      expect(
        TextNormalizer.normalizeName('CORDERO   BETANCUR\tMARIANA '),
        equals('CORDERO BETANCUR MARIANA'),
      );
    });

    test('normaliza cédulas numéricas y rechaza valores inválidos', () {
      expect(TextNormalizer.normalizeCedula(' 1035865406 '), equals('1035865406'));
      expect(TextNormalizer.normalizeCedula('43710337.0'), equals('43710337'));
      expect(
        () => TextNormalizer.normalizeCedula('ABC123'),
        throwsA(isA<AppException>()),
      );
      expect(
        () => TextNormalizer.normalizeCedula('   '),
        throwsA(isA<AppException>()),
      );
    });
  });
}

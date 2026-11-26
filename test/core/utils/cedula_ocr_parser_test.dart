import 'package:control_llegadas/core/utils/cedula_ocr_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CedulaOcrParser', () {
    test('extrae cédula con puntos o espacios y prioriza junto a NUMERO/NUIP', () {
      const textoClasica = '''
REPUBLICA DE COLOMBIA
IDENTIFICACION PERSONAL
CEDULA DE CIUDADANIA
NUMERO 1.035.865.406
APELLIDOS ARENAS SILVA
NOMBRES ASTRID JANETH
FECHA DE NACIMIENTO 12-05-1992
''';

      final candidatos = CedulaOcrParser.extraerCandidatos(textoClasica);
      expect(candidatos, isNotEmpty);
      expect(candidatos.first, equals('1035865406'));
    });

    test('soporta NUIP de cédula digital y separa fechas con guion', () {
      const textoDigital = '''
CEDULA DE CIUDADANIA DIGITAL
FECHA EXP 2023-08-15
NUIP 43.710.337
1 007 429 431
''';

      final candidatos = CedulaOcrParser.extraerCandidatos(textoDigital);
      expect(candidatos.first, equals('43710337'));
      expect(candidatos, contains('1007429431'));
      expect(candidatos, isNot(contains('20230815')));
    });

    test('prioriza cédula del renglón inferior del reverso (-M-/-F-)', () {
      const textoReverso = '''
FECHA DE NACIMIENTO 01-DIC-1992
0029378147A
P-0100120-00363674-M-1152693344-20150303
''';

      final candidatos = CedulaOcrParser.extraerCandidatos(textoReverso);
      expect(candidatos, isNotEmpty);
      expect(candidatos.first, equals('1152693344'));
    });

    test('retorna lista vacía cuando no hay números de longitud válida', () {
      expect(CedulaOcrParser.extraerCandidatos('TEXTO SIN NUMEROS 123'), isEmpty);
      expect(CedulaOcrParser.extraerCandidatos('   '), isEmpty);
    });
  });
}

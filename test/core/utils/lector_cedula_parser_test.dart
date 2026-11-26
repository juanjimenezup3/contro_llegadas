import 'package:control_llegadas/core/utils/lector_cedula_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LectorCedulaParser', () {
    test('identifica entradas manuales frente a tramas de lector USB 2D', () {
      expect(LectorCedulaParser.esPayloadLector('1152693344'), isFalse);
      expect(LectorCedulaParser.esPayloadLector('3344'), isFalse);
      expect(LectorCedulaParser.esPayloadLector('1.152.693.344'), isFalse);

      expect(
        LectorCedulaParser.esPayloadLector(
          'PubDSK_1 0043710337ALVAREZ ALVAREZ MARTHA 19850512 O+',
        ),
        isTrue,
      );
      expect(
        LectorCedulaParser.esPayloadLector('ICCOL1152693344<JIMENEZ'),
        isTrue,
      );
    });

    test('extrae cédula de PDF417 colombiano eliminando ceros a la izquierda', () {
      final candidatos8 = LectorCedulaParser.extraerCandidatos(
        'PubDSK_1 0043710337ALVAREZ ALVAREZ MARTHA ELENA 0F 19850512',
      );
      expect(candidatos8.first, equals('43710337'));

      final candidatos10 = LectorCedulaParser.extraerCandidatos(
        'PubDSK_1 1152693344JIMENEZ VALENCIA JUAN FERNANDO 19930101',
      );
      expect(candidatos10.first, equals('1152693344'));

      final candidatos7 = LectorCedulaParser.extraerCandidatos(
        'PubDSK_1 0001055573TORDECILLA DUEÑAS',
      );
      expect(candidatos7.first, equals('1055573'));
    });

    test('extrae cédula de QR o MRZ de cédula digital y prefijo CC_PDF417', () {
      final candidatosQr = LectorCedulaParser.extraerCandidatos(
        'NUIP:1152693344|NOMBRES:JUAN FERNANDO|APELLIDOS:JIMENEZ VALENCIA',
      );
      expect(candidatosQr.first, equals('1152693344'));

      final candidatosPrefijo = LectorCedulaParser.extraerCandidatos(
        'CC_PDF417:1152693344\nPubDSK_1   0043710337   ALVAREZ',
      );
      expect(candidatosPrefijo.first, equals('1152693344'));
      expect(candidatosPrefijo, contains('43710337'));
    });
  });
}

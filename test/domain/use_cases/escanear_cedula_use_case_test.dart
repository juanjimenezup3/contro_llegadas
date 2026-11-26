import 'dart:typed_data';

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/entities/metodo_registro.dart';
import 'package:control_llegadas/domain/entities/resultado_registro_llegada.dart';
import 'package:control_llegadas/domain/services/barcode_service.dart';
import 'package:control_llegadas/domain/services/ocr_service.dart';
import 'package:control_llegadas/domain/use_cases/escanear_cedula_use_case.dart';
import 'package:control_llegadas/domain/use_cases/registrar_llegada_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeOcrService implements OcrService {
  _FakeOcrService(this.textToReturn);

  String textToReturn;
  double? lastBrightness;

  @override
  Future<String> reconocerTexto(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    lastBrightness = brillo;
    return textToReturn;
  }
}

class _FakeBarcodeService implements BarcodeService {
  ResultadoCodigoBarras? resultToReturn;
  double? lastBrightness;

  @override
  Future<ResultadoCodigoBarras?> decodificarImagen(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    lastBrightness = brillo;
    return resultToReturn;
  }
}

void main() {
  group('EscanearCedulaUseCase', () {
    late AppDatabase appDatabase;
    late EmpleadoRepositoryImpl empleadoRepo;
    late LlegadaRepositoryImpl llegadaRepo;
    late _FakeBarcodeService fakeBarcode;
    late _FakeOcrService fakeOcr;
    late EscanearCedulaUseCase useCase;

    setUp(() async {
      appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      empleadoRepo = EmpleadoRepositoryImpl(
        EmpleadoLocalDatasource(appDatabase),
      );
      llegadaRepo = LlegadaRepositoryImpl(
        LlegadaLocalDatasource(appDatabase),
      );
      fakeBarcode = _FakeBarcodeService();
      fakeOcr = _FakeOcrService('');
      useCase = EscanearCedulaUseCase(
        barcodeService: fakeBarcode,
        ocrService: fakeOcr,
        empleadoRepository: empleadoRepo,
        registrarLlegadaUseCase: RegistrarLlegadaUseCase(
          empleadoRepository: empleadoRepo,
          llegadaRepository: llegadaRepo,
          nowProvider: () => DateTime(2026, 11, 25, 7, 10, 0),
        ),
      );

      await empleadoRepo.importarLote(const [
        Empleado(
          cedula: '43710337',
          nombre: 'ALVAREZ ALVAREZ MARTHA ELENA',
          puestoTrabajo: 'TAQUILLEROS',
        ),
      ]);
    });

    tearDown(() async {
      await appDatabase.close();
    });

    test('decodifica PDF417 de cédula, registra con método ESCANER y controla duplicado', () async {
      fakeBarcode.resultToReturn = const ResultadoCodigoBarras(
        formato: 'PDF417',
        contenido: 'CC_PDF417:0043710337\nPubDSK_1 0043710337ALVAREZ',
      );

      final primero =
          await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
      expect(primero.sinCedulaDetectada, isFalse);
      expect(primero.formatoCodigo, equals('PDF417'));
      expect(primero.cedulaDetectada, equals('43710337'));
      expect(primero.resultadoRegistro, isA<RegistroExitoso>());
      final exito = primero.resultadoRegistro! as RegistroExitoso;
      expect(exito.llegada.metodo, equals(MetodoRegistro.escaner));

      final segundo =
          await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
      expect(segundo.resultadoRegistro, isA<RegistroDuplicado>());
      expect(await llegadaRepo.contar(), equals(1));
    });

    test('retorna sinCedulaDetectada cuando no hay código en el cuadro y EmpleadoNoEncontrado si no existe', () async {
      fakeBarcode.resultToReturn = null;
      final vacio =
          await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
      expect(vacio.sinCedulaDetectada, isTrue);
      expect(vacio.resultadoRegistro, isNull);

      fakeBarcode.resultToReturn = const ResultadoCodigoBarras(
        formato: 'QRCode',
        contenido: 'NUIP:1099888777',
      );
      final noExiste =
          await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
      expect(noExiste.formatoCodigo, equals('QRCode'));
      expect(noExiste.cedulaDetectada, equals('1099888777'));
      expect(noExiste.resultadoRegistro, isA<EmpleadoNoEncontrado>());
    });

    test('registra llegada con OCR de texto cuando se invoca escanearBytes', () async {
      fakeOcr.textToReturn = 'CEDULA DE CIUDADANIA\nNUMERO 43.710.337';

      final primero = await useCase.escanearBytes(Uint8List.fromList([1, 2, 3]));
      expect(primero.sinCedulaDetectada, isFalse);
      expect(primero.cedulaDetectada, equals('43710337'));
      expect(primero.resultadoRegistro, isA<RegistroExitoso>());
    });

    test(
      'usa respaldo estricto REVERSO_OCR solo con empleados registrados cuando PDF417 es null',
      () async {
        fakeBarcode.resultToReturn = null;

        fakeOcr.textToReturn = 'P-0100120-00363674-M-99887766-20150303';
        final noRegistrado =
            await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
        expect(noRegistrado.sinCedulaDetectada, isTrue);
        expect(noRegistrado.resultadoRegistro, isNull);

        fakeOcr.textToReturn = 'P-0100120-00363674-M-43710337-20150303';
        final registrado =
            await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
        expect(registrado.sinCedulaDetectada, isFalse);
        expect(registrado.formatoCodigo, equals('REVERSO_OCR'));
        expect(registrado.cedulaDetectada, equals('43710337'));
        expect(registrado.resultadoRegistro, isA<RegistroExitoso>());
      },
    );

    test(
      'detectarCodigoBarras previsualiza sin registrar hasta confirmar y pasa brillo',
      () async {
        fakeBarcode.resultToReturn = const ResultadoCodigoBarras(
          formato: 'PDF417',
          contenido: 'CC_PDF417:0043710337\nPubDSK_1 0043710337ALVAREZ',
        );

        final previa = await useCase.detectarCodigoBarras(
          Uint8List.fromList([1, 2, 3]),
          brillo: 0.6,
        );
        expect(fakeBarcode.lastBrightness, equals(0.6));
        expect(previa.sinCedulaDetectada, isFalse);
        expect(previa.formatoCodigo, equals('PDF417'));
        expect(previa.cedulaDetectada, equals('43710337'));
        expect(previa.empleadoEncontrado?.nombre, equals('ALVAREZ ALVAREZ MARTHA ELENA'));
        expect(previa.llegadaHoyExistente, isNull);
        expect(await llegadaRepo.contar(), equals(0));

        await useCase.escanearCodigoBarras(Uint8List.fromList([1, 2, 3]));
        final previaDuplicada =
            await useCase.detectarCodigoBarras(Uint8List.fromList([1, 2, 3]));
        expect(previaDuplicada.llegadaHoyExistente, isNotNull);
      },
    );

    test(
      'detectarCodigoBarras usa respaldo estricto REVERSO_OCR y detectarTextoOcr expone no encontrado',
      () async {
        fakeBarcode.resultToReturn = null;
        fakeOcr.textToReturn = 'P-0100120-00363674-M-43710337-20150303';

        final reverso = await useCase.detectarCodigoBarras(
          Uint8List.fromList([1, 2, 3]),
          brillo: 0.5,
        );
        expect(fakeOcr.lastBrightness, equals(0.5));
        expect(reverso.formatoCodigo, equals('REVERSO_OCR'));
        expect(reverso.empleadoEncontrado?.cedula, equals('43710337'));
        expect(await llegadaRepo.contar(), equals(0));

        fakeOcr.textToReturn = 'CEDULA DE CIUDADANIA NUMERO 99.887.766';
        final noEncontrado = await useCase.detectarTextoOcr(
          Uint8List.fromList([1, 2, 3]),
          brillo: 0.4,
        );
        expect(fakeOcr.lastBrightness, equals(0.4));
        expect(noEncontrado.sinCedulaDetectada, isFalse);
        expect(noEncontrado.cedulaDetectada, equals('99887766'));
        expect(noEncontrado.empleadoEncontrado, isNull);
      },
    );
  });
}

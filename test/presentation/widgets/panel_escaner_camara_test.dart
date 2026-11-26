import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/local_camera_config_service.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/entities/llegada.dart';
import 'package:control_llegadas/domain/entities/metodo_registro.dart';
import 'package:control_llegadas/domain/entities/previsualizacion_escaneo_cedula.dart';
import 'package:control_llegadas/domain/services/barcode_service.dart';
import 'package:control_llegadas/domain/services/ocr_service.dart';
import 'package:control_llegadas/domain/use_cases/escanear_cedula_use_case.dart';
import 'package:control_llegadas/domain/use_cases/registrar_llegada_use_case.dart';
import 'package:control_llegadas/presentation/widgets/panel_escaner_camara.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _StubBarcodeService implements BarcodeService {
  @override
  Future<ResultadoCodigoBarras?> decodificarImagen(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async =>
      null;
}

class _StubOcrService implements OcrService {
  @override
  Future<String> reconocerTexto(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async =>
      '';
}

void main() {
  Future<void> pumpUntilFound(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 40; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      if (finder.evaluate().isNotEmpty) {
        return;
      }
    }
  }

  late AppDatabase appDatabase;
  late EmpleadoRepositoryImpl empleadoRepo;
  late LlegadaRepositoryImpl llegadaRepo;
  late RegistrarLlegadaUseCase registrarUseCase;
  late EscanearCedulaUseCase escanearUseCase;
  late Empleado empMartha;
  late Empleado empCarlos;

  setUp(() async {
    appDatabase = AppDatabase(
      pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
    );
    empleadoRepo = EmpleadoRepositoryImpl(EmpleadoLocalDatasource(appDatabase));
    llegadaRepo = LlegadaRepositoryImpl(LlegadaLocalDatasource(appDatabase));
    registrarUseCase = RegistrarLlegadaUseCase(
      empleadoRepository: empleadoRepo,
      llegadaRepository: llegadaRepo,
      nowProvider: () => DateTime(2026, 11, 25, 7, 30, 0),
    );
    escanearUseCase = EscanearCedulaUseCase(
      barcodeService: _StubBarcodeService(),
      ocrService: _StubOcrService(),
      empleadoRepository: empleadoRepo,
      registrarLlegadaUseCase: registrarUseCase,
    );

    await empleadoRepo.importarLote(const [
      Empleado(
        cedula: '43710337',
        nombre: 'ALVAREZ ALVAREZ MARTHA ELENA',
        puestoTrabajo: 'TAQUILLEROS',
      ),
      Empleado(
        cedula: '98625573',
        nombre: 'PEREZ CARLOS EDUARDO',
        puestoTrabajo: 'OPERARIO',
      ),
    ]);
    empMartha = (await empleadoRepo.buscarPorCedula('43710337'))!;
    empCarlos = (await empleadoRepo.buscarPorCedula('98625573'))!;
  });

  tearDown(() async {
    await appDatabase.close();
  });

  testWidgets(
    'confirmación en sitio registra llegada y mantiene botón Escanear estable sin Escaneando...',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 560,
              height: 520,
              child: PanelEscanerCamara(
                autoIniciarCamara: false,
                escanearCedulaUseCase: escanearUseCase,
                registrarLlegadaUseCase: registrarUseCase,
                deteccionInicial: PrevisualizacionEscaneoCedula(
                  empleadoEncontrado: empMartha,
                  cedulaDetectada: '43710337',
                  formatoCodigo: 'PDF417',
                  textoOcr: '',
                ),
                onConfirmarEmpleado: (emp, metodo) =>
                    registrarUseCase.registrarParaEmpleado(emp, metodo),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('camera_confirmation_card')), findsOneWidget);
      expect(find.text('ALVAREZ ALVAREZ MARTHA ELENA'), findsOneWidget);
      expect(find.byKey(const Key('camera_manual_scan_button')), findsOneWidget);
      expect(find.text('Escanear'), findsOneWidget);
      expect(find.text('Escaneando...'), findsNothing);

      await tester.tap(find.byKey(const Key('camera_confirm_yes_button')));
      await pumpUntilFound(tester, find.textContaining('✓ Confirmada:'));
      await tester.pump();

      expect(find.byKey(const Key('camera_confirmation_card')), findsNothing);
      final totalLlegadas = await tester.runAsync(() => llegadaRepo.contar());
      expect(totalLlegadas, equals(1));
    },
  );

  testWidgets(
    'permite corregir número detectado en el mismo panel sin salir y confirmar al empleado correcto',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 560,
              height: 520,
              child: PanelEscanerCamara(
                autoIniciarCamara: false,
                escanearCedulaUseCase: escanearUseCase,
                registrarLlegadaUseCase: registrarUseCase,
                deteccionInicial: PrevisualizacionEscaneoCedula(
                  empleadoEncontrado: empCarlos,
                  cedulaDetectada: '98625573',
                  formatoCodigo: 'OCR',
                  textoOcr: '98625573',
                ),
                onConfirmarEmpleado: (emp, metodo) =>
                    registrarUseCase.registrarParaEmpleado(emp, metodo),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const Key('camera_confirm_edit_button')));
      await tester.pump();

      expect(find.byKey(const Key('camera_correction_input')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('camera_correction_input')),
        '43710337',
      );
      await pumpUntilFound(
        tester,
        find.byKey(const Key('camera_correction_confirm_43710337')),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const Key('camera_correction_confirm_43710337')),
      );
      await pumpUntilFound(tester, find.textContaining('✓ Confirmada:'));
      await tester.pump();

      final llegadas = await tester.runAsync(
        () => llegadaRepo.obtenerPorFecha('2026-11-25'),
      );
      expect(llegadas, hasLength(1));
      expect(llegadas!.first.empleadoId, equals(empMartha.id));
    },
  );

  testWidgets(
    'oculta configuraciones por defecto tras la flecha, activa luz y guarda configuración',
    (tester) async {
      final configService = InMemoryCameraConfigService();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 560,
              height: 520,
              child: PanelEscanerCamara(
                autoIniciarCamara: false,
                cameraConfigService: configService,
                escanearCedulaUseCase: escanearUseCase,
                registrarLlegadaUseCase: registrarUseCase,
                onConfirmarEmpleado: (emp, metodo) =>
                    registrarUseCase.registrarParaEmpleado(emp, metodo),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('camera_settings_toggle')), findsOneWidget);
      expect(find.byKey(const Key('camera_light_toggle_chip')), findsNothing);
      expect(find.byKey(const Key('camera_save_config_button')), findsNothing);
      expect(find.byKey(const Key('camera_light_bar')), findsNothing);

      await tester.tap(find.byKey(const Key('camera_settings_toggle')));
      await tester.pump();

      expect(find.byKey(const Key('camera_light_toggle_chip')), findsOneWidget);
      expect(find.byKey(const Key('camera_save_config_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('camera_light_toggle_chip')));
      await tester.pump();

      expect(find.byKey(const Key('camera_light_bar')), findsOneWidget);
      expect(find.byKey(const Key('camera_screen_light_chip')), findsOneWidget);
      expect(find.byKey(const Key('camera_brightness_slider')), findsOneWidget);

      await tester.tap(find.byKey(const Key('camera_screen_light_chip')));
      await tester.pump();
      expect(find.text('Luz ON'), findsOneWidget);

      await tester.tap(find.byKey(const Key('camera_save_config_button')));
      await pumpUntilFound(
        tester,
        find.text('✓ Configuración de cámara guardada'),
      );
      await tester.pump();
      expect(configService.guardarCalls, equals(1));

      // Reconstruir el panel y verificar restauración automática de la configuración.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 560,
              height: 520,
              child: PanelEscanerCamara(
                key: const ValueKey('reopened_camera_panel'),
                autoIniciarCamara: false,
                cameraConfigService: configService,
                escanearCedulaUseCase: escanearUseCase,
                registrarLlegadaUseCase: registrarUseCase,
                onConfirmarEmpleado: (emp, metodo) =>
                    registrarUseCase.registrarParaEmpleado(emp, metodo),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('camera_settings_toggle')));
      await pumpUntilFound(tester, find.text('Luz ON'));
      expect(find.text('Luz ON'), findsOneWidget);
    },
  );

  testWidgets(
    'permite confirmar detección de cámara presionando Enter',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 560,
              height: 520,
              child: PanelEscanerCamara(
                autoIniciarCamara: false,
                escanearCedulaUseCase: escanearUseCase,
                registrarLlegadaUseCase: registrarUseCase,
                deteccionInicial: PrevisualizacionEscaneoCedula(
                  empleadoEncontrado: empMartha,
                  cedulaDetectada: '43710337',
                  formatoCodigo: 'PDF417',
                  textoOcr: '',
                ),
                onConfirmarEmpleado: (emp, metodo) =>
                    registrarUseCase.registrarParaEmpleado(emp, metodo),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('camera_confirmation_card')), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await pumpUntilFound(tester, find.textContaining('✓ Confirmada:'));
      await tester.pump();

      expect(find.byKey(const Key('camera_confirmation_card')), findsNothing);
      final totalLlegadas = await tester.runAsync(() => llegadaRepo.contar());
      expect(totalLlegadas, equals(1));
    },
  );

  testWidgets(
    'cuando empleado ya registró muestra aviso no bloqueante y permite seguir escaneando',
    (tester) async {
      var yaRegistradoLlamadas = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 560,
              height: 520,
              child: PanelEscanerCamara(
                autoIniciarCamara: false,
                escanearCedulaUseCase: escanearUseCase,
                registrarLlegadaUseCase: registrarUseCase,
                deteccionInicial: PrevisualizacionEscaneoCedula(
                  empleadoEncontrado: empMartha,
                  llegadaHoyExistente: Llegada(
                    id: 1,
                    empleadoId: empMartha.id!,
                    fecha: '2026-11-25',
                    hora: '07:05:00',
                    fechaHora: '2026-11-25 07:05:00',
                    metodo: MetodoRegistro.escaner,
                  ),
                  cedulaDetectada: '43710337',
                  formatoCodigo: 'PDF417',
                  textoOcr: '',
                ),
                onConfirmarEmpleado: (emp, metodo) =>
                    registrarUseCase.registrarParaEmpleado(emp, metodo),
                onYaRegistrado: (_, _) => yaRegistradoLlamadas++,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.byKey(const Key('camera_already_registered_banner')),
        findsOneWidget,
      );
      expect(
        find.textContaining('ALVAREZ ALVAREZ MARTHA ELENA ya registró hoy'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('camera_confirmation_card')), findsNothing);
      expect(find.byKey(const Key('camera_manual_scan_button')), findsOneWidget);
      expect(yaRegistradoLlamadas, equals(1));

      await tester.pump(const Duration(seconds: 5));
    },
  );
}

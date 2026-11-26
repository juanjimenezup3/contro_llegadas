import 'dart:io';

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/local_camera_config_service.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/services/barcode_service.dart';
import 'package:control_llegadas/domain/services/ocr_service.dart';
import 'package:control_llegadas/domain/services/save_dialog_service.dart';
import 'package:control_llegadas/main.dart';
import 'package:control_llegadas/presentation/widgets/panel_escaner_camara.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _TestBarcodeService implements BarcodeService {
  @override
  Future<ResultadoCodigoBarras?> decodificarImagen(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async =>
      null;
}

class _TestOcrService implements OcrService {
  @override
  Future<String> reconocerTexto(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async =>
      '';
}

class _TestSaveDialogService implements SaveDialogService {
  _TestSaveDialogService(this.saveDirectory);

  final String saveDirectory;
  String? lastGeneratedPath;

  @override
  Future<String> obtenerCarpetaReportesPorDefecto() async => saveDirectory;

  @override
  Future<String?> seleccionarRutaGuardarExcel({
    required String defaultFileName,
    String? initialDirectory,
  }) async {
    lastGeneratedPath = p.join(saveDirectory, defaultFileName);
    return lastGeneratedPath;
  }

  @override
  Future<String> obtenerCarpetaRespaldosPorDefecto() async {
    final dir = Directory(p.join(saveDirectory, 'Respaldos'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir.path;
  }

  @override
  Future<String?> seleccionarRutaGuardarRespaldo({
    required String defaultFileName,
    String? initialDirectory,
  }) async =>
      p.join(await obtenerCarpetaRespaldosPorDefecto(), defaultFileName);
}

void main() {
  Future<void> pumpUntilFound(
    WidgetTester tester,
    Finder finder,
  ) async {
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

  testWidgets(
    'Flujo completo de registro, colisión, duplicado, empleados, historial y exportación Excel',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('widget_export_test_'),
      );
      addTearDown(() async {
        await tester.runAsync(() async {
          if (tempDir != null && await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      });

      final appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );

      await tester.runAsync(() async {
        final repo = EmpleadoRepositoryImpl(
          EmpleadoLocalDatasource(appDatabase),
        );
        await repo.importarLote(const [
          Empleado(
            cedula: '43710337',
            nombre: 'ALVAREZ ALVAREZ MARTHA ELENA',
            puestoTrabajo: 'TAQUILLEROS',
          ),
          Empleado(
            cedula: '98625573',
            nombre: 'EMPLEADO UNO COLISION',
            puestoTrabajo: 'OPERARIO',
          ),
          Empleado(
            cedula: '1055573',
            nombre: 'EMPLEADO DOS COLISION',
            puestoTrabajo: 'OPERARIO',
          ),
        ]);
      });

      final saveDialogService = _TestSaveDialogService(tempDir!.path);
      final dependencies = AppDependencies.create(
        appDatabase: appDatabase,
        barcodeService: _TestBarcodeService(),
        ocrService: _TestOcrService(),
        saveDialogService: saveDialogService,
        cameraConfigService: InMemoryCameraConfigService(),
        nowProvider: () => DateTime(2026, 11, 25, 7, 3, 21),
      );

      await tester.pumpWidget(ControlLlegadasApp(dependencies: dependencies));
      await pumpUntilFound(tester, find.text('✓ Conectada'));
      await pumpUntilFound(
        tester,
        find.text('Aún no hay llegadas registradas hoy.'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Registro de llegadas'), findsOneWidget);
      expect(find.text('3 empleados'), findsOneWidget);
      expect(find.text('Lector USB 2D listo'), findsOneWidget);
      expect(find.byKey(const Key('registro_scan_button')), findsOneWidget);

      // 1. Vista previa en vivo y registro por cédula completa
      await tester.enterText(
        find.byKey(const Key('registro_input_field')),
        '43710337',
      );
      await pumpUntilFound(
        tester,
        find.byKey(const Key('registro_sugerencias_panel')),
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('registro_sugerencias_panel')),
          matching: find.text('ALVAREZ ALVAREZ MARTHA ELENA'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('registro_submit_button')));
      await pumpUntilFound(tester, find.text('✓ Llegada registrada'));
      await tester.pumpAndSettle();

      expect(find.text('✓ Llegada registrada'), findsOneWidget);
      expect(find.text('Llegadas hoy: 1'), findsOneWidget);
      expect(find.text('Último'), findsOneWidget);
      expect(find.text('#1'), findsOneWidget);
      expect(find.byKey(const Key('banner_delete_last_button')), findsOneWidget);

      // 1b. Deshacer/borrar último registro directo desde el banner si se equivocó
      await tester.tap(find.byKey(const Key('banner_delete_last_button')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('llegada_confirm_delete_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llegada_confirm_delete_button')));
      await pumpUntilFound(tester, find.text('Llegadas hoy: 0'));
      await tester.pumpAndSettle();

      // Re-registrar a 43710337
      await tester.enterText(
        find.byKey(const Key('registro_input_field')),
        '43710337',
      );
      await tester.tap(find.byKey(const Key('registro_submit_button')));
      await pumpUntilFound(tester, find.text('Llegadas hoy: 1'));
      await tester.pumpAndSettle();

      // 2. Intento duplicado en el mismo día
      await tester.enterText(
        find.byKey(const Key('registro_input_field')),
        '43710337',
      );
      await tester.tap(find.byKey(const Key('registro_submit_button')));
      await pumpUntilFound(tester, find.text('⚠️ Llegada ya registrada'));
      await tester.pumpAndSettle();

      expect(find.text('⚠️ Llegada ya registrada'), findsOneWidget);
      expect(find.text('Hoy: 07:03 AM'), findsOneWidget);

      // 3. Colisión en últimos 4 dígitos (5573) -> muestra lista y pide confirmación
      await tester.enterText(
        find.byKey(const Key('registro_input_field')),
        '5573',
      );
      await pumpUntilFound(tester, find.text('Posibles coincidencias (2):'));
      await tester.tap(find.byKey(const Key('registro_submit_button')));
      await pumpUntilFound(
        tester,
        find.text('Se encontraron 2 empleados terminados en "5573"'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Llegadas hoy: 1'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Registrar').first);
      await pumpUntilFound(
        tester,
        find.byKey(const Key('collision_confirm_dialog')),
      );
      await tester.pumpAndSettle();

      // Cancelar confirmación mantiene intactas las llegadas
      await tester.tap(find.byKey(const Key('collision_confirm_cancel_button')));
      await tester.pumpAndSettle();
      expect(find.text('Llegadas hoy: 1'), findsOneWidget);

      // Volver a seleccionar y confirmar llegada con tecla Enter
      await tester.tap(find.widgetWithText(FilledButton, 'Registrar').first);
      await pumpUntilFound(
        tester,
        find.byKey(const Key('collision_confirm_dialog')),
      );
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await pumpUntilFound(tester, find.text('✓ Llegada registrada'));
      await tester.pumpAndSettle();

      expect(find.text('Llegadas hoy: 2'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('Último'), findsOneWidget);

      // 3b. Simulación de lector USB 2D sobre el campo principal con empleado 2
      await tester.enterText(
        find.byKey(const Key('registro_input_field')),
        'PubDSK_1 0098625573EMPLEADO UNO COLISION 19900101',
      );
      await tester.tap(find.byKey(const Key('registro_submit_button')));
      await pumpUntilFound(tester, find.text('Llegadas hoy: 3'));
      await tester.pumpAndSettle();

      // 4. Navegación a Empleados y CRUD completo
      await tester.tap(find.text('Empleados'));
      await pumpUntilFound(tester, find.text('Mostrando: 3'));
      await tester.pumpAndSettle();
      expect(find.text('ALVAREZ ALVAREZ MARTHA ELENA'), findsOneWidget);

      // Crear empleado nuevo
      await tester.tap(find.byKey(const Key('empleados_add_button')));
      await pumpUntilFound(tester, find.text('Nuevo empleado'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('empleado_form_cedula')),
        '1099112233',
      );
      await tester.enterText(
        find.byKey(const Key('empleado_form_nombre')),
        'perez gomez carlos',
      );
      await tester.enterText(
        find.byKey(const Key('empleado_form_puesto')),
        'TAQUILLEROS',
      );
      await tester.tap(find.byKey(const Key('empleado_form_submit')));
      await pumpUntilFound(
        tester,
        find.text('Empleado creado correctamente.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Mostrando: 4'), findsOneWidget);
      expect(find.text('PEREZ GOMEZ CARLOS'), findsOneWidget);

      // Editar empleado recién creado
      await tester.tap(find.byKey(const Key('empleado_edit_1099112233')));
      await pumpUntilFound(tester, find.text('Editar empleado'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('empleado_form_nombre')),
        'PEREZ GOMEZ CARLOS ANDRES',
      );
      await tester.tap(find.byKey(const Key('empleado_form_submit')));
      await pumpUntilFound(
        tester,
        find.text('Empleado actualizado correctamente.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('PEREZ GOMEZ CARLOS ANDRES'), findsOneWidget);

      // Eliminar empleado sin llegadas
      await tester.tap(find.byKey(const Key('empleado_delete_1099112233')));
      await pumpUntilFound(
        tester,
        find.byKey(const Key('empleado_confirm_delete_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('empleado_confirm_delete_button')));
      await pumpUntilFound(tester, find.text('Mostrando: 3'));
      await tester.pumpAndSettle();
      expect(find.text('PEREZ GOMEZ CARLOS ANDRES'), findsNothing);

      // 5. Navegación a Historial, CRUD de llegadas y exportación a Excel
      await tester.tap(find.text('Historial'));
      await pumpUntilFound(tester, find.text('Historial de llegadas'));
      await pumpUntilFound(tester, find.text('Registros: 3'));
      await tester.pumpAndSettle();
      expect(find.text('Registros: 3'), findsOneWidget);

      // Editar hora de una llegada
      await tester.tap(find.byTooltip('Editar llegada').first);
      await pumpUntilFound(tester, find.text('Editar llegada'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('llegada_form_hora')),
        '08:45:00',
      );
      await tester.tap(find.byKey(const Key('llegada_form_submit')));
      await pumpUntilFound(tester, find.text('08:45 AM'));
      await tester.pumpAndSettle();
      expect(find.text('08:45 AM'), findsOneWidget);

      // Eliminar una llegada con confirmación
      await tester.tap(find.byTooltip('Eliminar llegada').first);
      await pumpUntilFound(
        tester,
        find.byKey(const Key('llegada_confirm_delete_button')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llegada_confirm_delete_button')));
      await pumpUntilFound(tester, find.text('Registros: 2'));
      await tester.pumpAndSettle();
      expect(find.text('Registros: 2'), findsOneWidget);

      // Crear llegada manual desde Historial para el empleado recién eliminado
      await tester.tap(find.byKey(const Key('historial_add_button')));
      await pumpUntilFound(tester, find.text('Nueva llegada manual'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llegada_form_empleado')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('EMPLEADO UNO COLISION (98625573)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('llegada_form_submit')));
      await pumpUntilFound(tester, find.text('Registros: 3'));
      await tester.pumpAndSettle();
      expect(find.text('Registros: 3'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('historial_export_excel_button')),
      );
      await pumpUntilFound(tester, find.textContaining('Excel exportado'));
      await tester.pumpAndSettle();

      expect(saveDialogService.lastGeneratedPath, isNotNull);
      final exportedExists = await tester.runAsync(
        () => File(saveDialogService.lastGeneratedPath!).exists(),
      );
      expect(exportedExists, isTrue);

      // 6. Navegación a Sistema y creación de copia de seguridad rápida
      await tester.tap(find.text('Sistema'));
      await pumpUntilFound(
        tester,
        find.textContaining('Carpeta predeterminada:'),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sistema_quick_backup_button')));
      await pumpUntilFound(
        tester,
        find.textContaining('Copia de seguridad guardada:'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Copias locales guardadas (1)'), findsOneWidget);

      await tester.runAsync(() => appDatabase.close());
    },
  );

  testWidgets(
    'Vista compartida cámara y registro manual se adapta a media pantalla sin desbordar',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(680, 760);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final tempDir = await tester.runAsync(
        () => Directory.systemTemp.createTemp('widget_half_screen_test_'),
      );
      addTearDown(() async {
        await tester.runAsync(() async {
          if (tempDir != null && await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        });
      });

      final appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      await tester.runAsync(() async {
        final repo = EmpleadoRepositoryImpl(
          EmpleadoLocalDatasource(appDatabase),
        );
        await repo.importarLote(const [
          Empleado(
            cedula: '43710337',
            nombre: 'ALVAREZ ALVAREZ MARTHA ELENA',
            puestoTrabajo: 'TAQUILLEROS',
          ),
        ]);
      });

      final dependencies = AppDependencies.create(
        appDatabase: appDatabase,
        barcodeService: _TestBarcodeService(),
        ocrService: _TestOcrService(),
        saveDialogService: _TestSaveDialogService(tempDir!.path),
        cameraConfigService: InMemoryCameraConfigService(),
        nowProvider: () => DateTime(2026, 11, 25, 7, 15, 0),
      );

      await tester.pumpWidget(ControlLlegadasApp(dependencies: dependencies));
      await pumpUntilFound(tester, find.byType(PanelEscanerCamara));
      await tester.pumpAndSettle();

      expect(find.byType(PanelEscanerCamara), findsOneWidget);
      expect(find.byKey(const Key('camera_settings_toggle')), findsOneWidget);
      expect(find.byKey(const Key('camera_light_toggle_chip')), findsNothing);
      expect(find.byKey(const Key('camera_manual_scan_button')), findsOneWidget);
      expect(find.byKey(const Key('registro_input_field')), findsOneWidget);
      expect(find.byKey(const Key('registro_submit_button')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('camera_settings_toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('camera_light_toggle_chip')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Apagar cámara y usar modo solo manual
      await tester.tap(find.byKey(const Key('registro_scan_button')));
      await tester.pumpAndSettle();
      expect(find.byType(PanelEscanerCamara), findsNothing);
      expect(find.byKey(const Key('registro_input_field')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Volver a encender cámara
      await tester.tap(find.byKey(const Key('registro_scan_button')));
      await pumpUntilFound(tester, find.byType(PanelEscanerCamara));
      await tester.pump();
      expect(find.byType(PanelEscanerCamara), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() => appDatabase.close());
    },
  );
}

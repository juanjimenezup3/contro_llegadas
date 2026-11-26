import 'package:flutter/material.dart';

import 'core/constants/app_constants.dart';
import 'core/database/app_database.dart';
import 'core/database/database_path_provider.dart';
import 'data/datasources/local/empleado_local_datasource.dart';
import 'data/datasources/local/llegada_local_datasource.dart';
import 'data/datasources/local/local_camera_config_service.dart';
import 'data/datasources/local/windows_native_service.dart';
import 'data/repositories/empleado_repository_impl.dart';
import 'data/repositories/llegada_repository_impl.dart';
import 'domain/services/barcode_service.dart';
import 'domain/services/camera_config_service.dart';
import 'domain/services/ocr_service.dart';
import 'domain/services/save_dialog_service.dart';
import 'domain/use_cases/escanear_cedula_use_case.dart';
import 'domain/use_cases/exportar_reporte_excel_use_case.dart';
import 'domain/use_cases/gestionar_copias_seguridad_use_case.dart';
import 'domain/use_cases/gestionar_empleados_use_case.dart';
import 'domain/use_cases/gestionar_llegadas_use_case.dart';
import 'domain/use_cases/obtener_llegadas_use_case.dart';
import 'domain/use_cases/registrar_llegada_use_case.dart';
import 'domain/use_cases/verificar_base_datos_use_case.dart';
import 'presentation/pages/home/home_page.dart';
import 'presentation/theme/app_theme.dart';

/// Contenedor explícito de dependencias construidas para la aplicación local.
class AppDependencies {
  const AppDependencies({
    required this.verificarBaseDatosUseCase,
    required this.registrarLlegadaUseCase,
    required this.obtenerLlegadasUseCase,
    required this.gestionarLlegadasUseCase,
    required this.gestionarEmpleadosUseCase,
    required this.escanearCedulaUseCase,
    required this.exportarReporteExcelUseCase,
    required this.gestionarCopiasSeguridadUseCase,
    required this.saveDialogService,
    required this.cameraConfigService,
  });

  factory AppDependencies.create({
    required AppDatabase appDatabase,
    BarcodeService? barcodeService,
    OcrService? ocrService,
    SaveDialogService? saveDialogService,
    CameraConfigService? cameraConfigService,
    DateTime Function()? nowProvider,
  }) {
    final nativeService =
        (barcodeService == null ||
                ocrService == null ||
                saveDialogService == null)
            ? WindowsNativeService()
            : null;

    final resolvedBarcodeService = barcodeService ?? nativeService!;
    final resolvedOcrService = ocrService ?? nativeService!;
    final resolvedSaveDialogService = saveDialogService ?? nativeService!;

    final empleadoRepository = EmpleadoRepositoryImpl(
      EmpleadoLocalDatasource(appDatabase),
    );
    final llegadaRepository = LlegadaRepositoryImpl(
      LlegadaLocalDatasource(appDatabase),
    );

    final registrarLlegadaUseCase = RegistrarLlegadaUseCase(
      empleadoRepository: empleadoRepository,
      llegadaRepository: llegadaRepository,
      nowProvider: nowProvider,
    );
    final obtenerLlegadasUseCase = ObtenerLlegadasUseCase(
      llegadaRepository: llegadaRepository,
      nowProvider: nowProvider,
    );

    return AppDependencies(
      verificarBaseDatosUseCase: VerificarBaseDatosUseCase(
        appDatabase: appDatabase,
        empleadoRepository: empleadoRepository,
        llegadaRepository: llegadaRepository,
      ),
      registrarLlegadaUseCase: registrarLlegadaUseCase,
      obtenerLlegadasUseCase: obtenerLlegadasUseCase,
      gestionarLlegadasUseCase: GestionarLlegadasUseCase(
        llegadaRepository: llegadaRepository,
        empleadoRepository: empleadoRepository,
      ),
      gestionarEmpleadosUseCase: GestionarEmpleadosUseCase(
        empleadoRepository: empleadoRepository,
      ),
      escanearCedulaUseCase: EscanearCedulaUseCase(
        barcodeService: resolvedBarcodeService,
        ocrService: resolvedOcrService,
        empleadoRepository: empleadoRepository,
        registrarLlegadaUseCase: registrarLlegadaUseCase,
      ),
      exportarReporteExcelUseCase: ExportarReporteExcelUseCase(
        obtenerLlegadasUseCase: obtenerLlegadasUseCase,
        empleadoRepository: empleadoRepository,
        nowProvider: nowProvider,
      ),
      gestionarCopiasSeguridadUseCase: GestionarCopiasSeguridadUseCase(
        appDatabase: appDatabase,
        saveDialogService: resolvedSaveDialogService,
        nowProvider: nowProvider,
      ),
      saveDialogService: resolvedSaveDialogService,
      cameraConfigService: cameraConfigService ?? LocalCameraConfigService(),
    );
  }

  final VerificarBaseDatosUseCase verificarBaseDatosUseCase;
  final RegistrarLlegadaUseCase registrarLlegadaUseCase;
  final ObtenerLlegadasUseCase obtenerLlegadasUseCase;
  final GestionarLlegadasUseCase gestionarLlegadasUseCase;
  final GestionarEmpleadosUseCase gestionarEmpleadosUseCase;
  final EscanearCedulaUseCase escanearCedulaUseCase;
  final ExportarReporteExcelUseCase exportarReporteExcelUseCase;
  final GestionarCopiasSeguridadUseCase gestionarCopiasSeguridadUseCase;
  final SaveDialogService saveDialogService;
  final CameraConfigService cameraConfigService;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  final appDatabase = AppDatabase(pathProvider: DatabasePathProvider());
  final dependencies = AppDependencies.create(appDatabase: appDatabase);

  runApp(ControlLlegadasApp(dependencies: dependencies));
}

/// Widget raíz de la aplicación de escritorio Control de Llegadas.
class ControlLlegadasApp extends StatelessWidget {
  const ControlLlegadasApp({
    super.key,
    required this.dependencies,
  });

  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: HomePage(
        verificarBaseDatosUseCase: dependencies.verificarBaseDatosUseCase,
        registrarLlegadaUseCase: dependencies.registrarLlegadaUseCase,
        obtenerLlegadasUseCase: dependencies.obtenerLlegadasUseCase,
        gestionarLlegadasUseCase: dependencies.gestionarLlegadasUseCase,
        gestionarEmpleadosUseCase: dependencies.gestionarEmpleadosUseCase,
        escanearCedulaUseCase: dependencies.escanearCedulaUseCase,
        exportarReporteExcelUseCase: dependencies.exportarReporteExcelUseCase,
        gestionarCopiasSeguridadUseCase:
            dependencies.gestionarCopiasSeguridadUseCase,
        saveDialogService: dependencies.saveDialogService,
        cameraConfigService: dependencies.cameraConfigService,
      ),
    );
  }
}

import 'dart:io';

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/core/errors/app_exception.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/services/save_dialog_service.dart';
import 'package:control_llegadas/domain/use_cases/gestionar_copias_seguridad_use_case.dart';
import 'package:control_llegadas/domain/use_cases/registrar_llegada_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _BackupSaveDialogStub implements SaveDialogService {
  _BackupSaveDialogStub(this.backupsDir);

  final String backupsDir;

  @override
  Future<String> obtenerCarpetaReportesPorDefecto() async => backupsDir;

  @override
  Future<String> obtenerCarpetaRespaldosPorDefecto() async {
    await Directory(backupsDir).create(recursive: true);
    return backupsDir;
  }

  @override
  Future<String?> seleccionarRutaGuardarExcel({
    required String defaultFileName,
    String? initialDirectory,
  }) async =>
      null;

  @override
  Future<String?> seleccionarRutaGuardarRespaldo({
    required String defaultFileName,
    String? initialDirectory,
  }) async =>
      p.join(backupsDir, defaultFileName);
}

void main() {
  group('GestionarCopiasSeguridadUseCase', () {
    late Directory tempDir;
    late String activeDbPath;
    late AppDatabase appDatabase;
    late GestionarCopiasSeguridadUseCase useCase;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('backup_test_');
      activeDbPath = p.join(tempDir.path, 'active', 'control_llegadas.db');
      final backupsDir = p.join(tempDir.path, 'Respaldos');

      appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: activeDbPath),
      );
      final empleadoRepo = EmpleadoRepositoryImpl(
        EmpleadoLocalDatasource(appDatabase),
      );
      final llegadaRepo = LlegadaRepositoryImpl(
        LlegadaLocalDatasource(appDatabase),
      );

      await empleadoRepo.importarLote(const [
        Empleado(
          cedula: '1152693344',
          nombre: 'JUAN FERNANDO JIMENEZ VALENCIA',
          puestoTrabajo: 'AUXILIAR LOGISTICO',
        ),
      ]);
      final registrarUseCase = RegistrarLlegadaUseCase(
        empleadoRepository: empleadoRepo,
        llegadaRepository: llegadaRepo,
        nowProvider: () => DateTime(2026, 11, 25, 7, 30, 0),
      );
      await registrarUseCase.registrarPorEntrada('1152693344');

      useCase = GestionarCopiasSeguridadUseCase(
        appDatabase: appDatabase,
        saveDialogService: _BackupSaveDialogStub(backupsDir),
        nowProvider: () => DateTime(2026, 11, 25, 21, 5, 0),
      );
    });

    tearDown(() async {
      await appDatabase.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('crea copia consistente con VACUUM INTO y la lista localmente', () async {
      final info = await useCase.crearCopiaRapida();

      expect(await File(info.rutaArchivo).exists(), isTrue);
      expect(info.tamanoBytes, greaterThan(0));

      final backupDb = await databaseFactoryFfi.openDatabase(
        info.rutaArchivo,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final empleados = await backupDb.query('empleados');
      final llegadas = await backupDb.query('llegadas');
      await backupDb.close();

      expect(empleados.length, equals(1));
      expect(empleados.first['cedula'], equals('1152693344'));
      expect(llegadas.length, equals(1));

      final listado = await useCase.listarCopiasLocales();
      expect(listado.length, equals(1));
      expect(listado.first.nombreArchivo, equals(info.nombreArchivo));
    });

    test('impide sobrescribir la base de datos activa', () async {
      expect(
        () => useCase.crearCopiaEnRuta(activeDbPath),
        throwsA(isA<AppDatabaseException>()),
      );
    });
  });
}

import 'dart:io';

import 'package:control_llegadas/core/constants/database_constants.dart';
import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/use_cases/verificar_base_datos_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('Base de datos SQLite local', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('control_llegadas_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('DatabasePathProvider resuelve LOCALAPPDATA\\ControlLlegadas\\control_llegadas.db', () async {
      final provider = DatabasePathProvider(
        environment: {'LOCALAPPDATA': tempDir.path},
      );

      final dbPath = await provider.getDatabasePath();

      expect(
        dbPath,
        equals(p.join(tempDir.path, 'ControlLlegadas', DatabaseConstants.databaseFileName)),
      );
      expect(await Directory(p.dirname(dbPath)).exists(), isTrue);
    });

    test('AppDatabase inicializa esquema, foreign keys y persiste tras cerrar y reabrir', () async {
      final customDbPath = p.join(tempDir.path, 'ControlLlegadas', DatabaseConstants.databaseFileName);
      final provider = DatabasePathProvider(customPath: customDbPath);

      final dbInstance1 = AppDatabase(pathProvider: provider);
      final sqlite1 = await dbInstance1.database;

      expect(await dbInstance1.hasRequiredTables(), isTrue);
      final fkRows = await sqlite1.rawQuery('PRAGMA foreign_keys');
      expect(fkRows.first['foreign_keys'], equals(1));
      expect(await File(customDbPath).exists(), isTrue);

      final statBeforeClose = await File(customDbPath).stat();
      await dbInstance1.close();

      final dbInstance2 = AppDatabase(pathProvider: provider);
      final empleadoRepo = EmpleadoRepositoryImpl(EmpleadoLocalDatasource(dbInstance2));
      final llegadaRepo = LlegadaRepositoryImpl(LlegadaLocalDatasource(dbInstance2));
      final verificarUseCase = VerificarBaseDatosUseCase(
        appDatabase: dbInstance2,
        empleadoRepository: empleadoRepo,
        llegadaRepository: llegadaRepo,
      );

      final estado = await verificarUseCase();
      expect(estado.conectada, isTrue);
      expect(estado.tablasPreparadas, isTrue);
      expect(estado.totalEmpleados, equals(0));
      expect(estado.totalLlegadas, equals(0));
      expect(estado.ruta, equals(customDbPath));

      final statAfterReopen = await File(customDbPath).stat();
      expect(statAfterReopen.size, equals(statBeforeClose.size));

      await dbInstance2.close();
    });

    test('AppDatabase migra esquema v1 a v2 agregando puesto_trabajo sin perder datos', () async {
      sqfliteFfiInit();
      final legacyDbPath = p.join(tempDir.path, 'legacy_v1.db');
      final legacyDb = await databaseFactoryFfi.openDatabase(
        legacyDbPath,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE ${DatabaseConstants.tableEmpleados} (
                ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
                ${DatabaseConstants.colCedula} TEXT NOT NULL UNIQUE,
                ${DatabaseConstants.colNombre} TEXT NOT NULL,
                ${DatabaseConstants.colEstado} TEXT NOT NULL DEFAULT 'ACTIVO'
              )
            ''');
            await db.execute('''
              CREATE TABLE ${DatabaseConstants.tableLlegadas} (
                ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
                ${DatabaseConstants.colEmpleadoId} INTEGER NOT NULL,
                ${DatabaseConstants.colFecha} TEXT NOT NULL,
                ${DatabaseConstants.colHora} TEXT NOT NULL,
                ${DatabaseConstants.colFechaHora} TEXT NOT NULL,
                ${DatabaseConstants.colMetodo} TEXT NOT NULL
              )
            ''');
            await db.insert(DatabaseConstants.tableEmpleados, {
              DatabaseConstants.colCedula: '43710337',
              DatabaseConstants.colNombre: 'EMPLEADO PREVIO',
              DatabaseConstants.colEstado: 'ACTIVO',
            });
          },
        ),
      );
      await legacyDb.close();

      final migratedDb = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: legacyDbPath),
      );
      final sqlite = await migratedDb.database;

      final columns = await sqlite.rawQuery(
        'PRAGMA table_info(${DatabaseConstants.tableEmpleados})',
      );
      expect(
        columns.any((c) => c['name'] == DatabaseConstants.colPuestoTrabajo),
        isTrue,
      );

      final rows = await sqlite.query(DatabaseConstants.tableEmpleados);
      expect(rows.length, equals(1));
      expect(rows.first[DatabaseConstants.colCedula], equals('43710337'));
      expect(rows.first[DatabaseConstants.colNombre], equals('EMPLEADO PREVIO'));

      await migratedDb.close();
    });
  });
}

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../constants/database_constants.dart';
import '../errors/app_exception.dart';
import 'database_path_provider.dart';

/// Administra el ciclo de vida y el esquema inicial de la base de datos SQLite local.
class AppDatabase {
  AppDatabase({
    required DatabasePathProvider pathProvider,
    DatabaseFactory? databaseFactory,
  })  : _pathProvider = pathProvider,
        _databaseFactory = databaseFactory ?? _initFfiFactory();

  static bool _ffiInitialized = false;

  final DatabasePathProvider _pathProvider;
  final DatabaseFactory _databaseFactory;
  Database? _database;

  static DatabaseFactory _initFfiFactory() {
    if (!_ffiInitialized) {
      sqfliteFfiInit();
      _ffiInitialized = true;
    }
    return databaseFactoryFfi;
  }

  /// Devuelve la instancia abierta de SQLite, inicializándola de forma perezosa.
  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }

    try {
      final dbPath = await _pathProvider.getDatabasePath();
      final db = await _databaseFactory.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: DatabaseConstants.databaseVersion,
          onConfigure: _onConfigure,
          onCreate: _onCreate,
          onUpgrade: _onUpgrade,
        ),
      );
      _database = db;
      return db;
    } catch (error) {
      if (error is AppDatabaseException) {
        rethrow;
      }
      throw AppDatabaseException(
        'No fue posible abrir la base de datos SQLite local.',
        cause: error,
      );
    }
  }

  /// Retorna la ruta persistente configurada para el archivo SQLite.
  Future<String> getDatabasePath() => _pathProvider.getDatabasePath();

  /// Verifica que las tablas requeridas existan en el catálogo de SQLite.
  Future<bool> hasRequiredTables() async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT name
      FROM sqlite_master
      WHERE type = 'table' AND name IN (?, ?)
      ''',
      [DatabaseConstants.tableEmpleados, DatabaseConstants.tableLlegadas],
    );

    final tableNames = rows.map((row) => row['name']).whereType<String>().toSet();
    return tableNames.contains(DatabaseConstants.tableEmpleados) &&
        tableNames.contains(DatabaseConstants.tableLlegadas);
  }

  /// Cierra la conexión activa a la base de datos.
  Future<void> close() async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      await existing.close();
    }
    _database = null;
  }

  /// Crea una copia de seguridad consistente de la base de datos en [rutaDestino].
  Future<void> crearCopiaSeguridad(String rutaDestino) async {
    final activePath = await getDatabasePath();
    if (activePath != inMemoryDatabasePath &&
        p.canonicalize(rutaDestino) == p.canonicalize(activePath)) {
      throw const AppDatabaseException(
        'La copia de seguridad no puede sobrescribir la base de datos activa.',
      );
    }

    try {
      final targetFile = File(rutaDestino);
      final parentDir = Directory(p.dirname(targetFile.path));
      if (!await parentDir.exists()) {
        await parentDir.create(recursive: true);
      }
      if (await targetFile.exists()) {
        await targetFile.delete();
      }

      final db = await database;
      await db.execute('VACUUM INTO ?', [targetFile.path]);
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'No se pudo crear la copia de seguridad local.',
        cause: error,
      );
    }
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE ${DatabaseConstants.tableEmpleados} (
        ${DatabaseConstants.colId} INTEGER PRIMARY KEY AUTOINCREMENT,
        ${DatabaseConstants.colCedula} TEXT NOT NULL UNIQUE,
        ${DatabaseConstants.colNombre} TEXT NOT NULL,
        ${DatabaseConstants.colPuestoTrabajo} TEXT,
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
        ${DatabaseConstants.colMetodo} TEXT NOT NULL CHECK (
          ${DatabaseConstants.colMetodo} IN ('ESCANER', 'CEDULA', 'ULTIMOS_4')
        ),
        FOREIGN KEY (${DatabaseConstants.colEmpleadoId})
          REFERENCES ${DatabaseConstants.tableEmpleados} (${DatabaseConstants.colId})
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE INDEX ${DatabaseConstants.idxLlegadasEmpleadoFecha}
      ON ${DatabaseConstants.tableLlegadas} (
        ${DatabaseConstants.colEmpleadoId},
        ${DatabaseConstants.colFecha}
      )
    ''');

    await db.execute('''
      CREATE INDEX ${DatabaseConstants.idxLlegadasFecha}
      ON ${DatabaseConstants.tableLlegadas} (${DatabaseConstants.colFecha})
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final columns = await db.rawQuery(
        'PRAGMA table_info(${DatabaseConstants.tableEmpleados})',
      );
      final hasPuestoTrabajo = columns.any(
        (col) => col['name'] == DatabaseConstants.colPuestoTrabajo,
      );
      if (!hasPuestoTrabajo) {
        await db.execute('''
          ALTER TABLE ${DatabaseConstants.tableEmpleados}
          ADD COLUMN ${DatabaseConstants.colPuestoTrabajo} TEXT
        ''');
      }
    }
  }
}

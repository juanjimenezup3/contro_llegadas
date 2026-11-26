import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../core/constants/database_constants.dart';
import '../../../core/database/app_database.dart';
import '../../models/empleado_model.dart';

/// Fuente de datos local SQLite para la tabla `empleados`.
class EmpleadoLocalDatasource {
  const EmpleadoLocalDatasource(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<EmpleadoModel>> obtenerTodos() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableEmpleados,
      orderBy: '${DatabaseConstants.colNombre} ASC',
    );
    return rows.map(EmpleadoModel.fromMap).toList();
  }

  Future<EmpleadoModel?> buscarPorCedula(String cedula) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableEmpleados,
      where: '${DatabaseConstants.colCedula} = ?',
      whereArgs: [cedula.trim()],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return EmpleadoModel.fromMap(rows.first);
  }

  Future<List<EmpleadoModel>> buscarPorUltimos4(String ultimos4) async {
    final db = await _appDatabase.database;
    final suffix = ultimos4.trim();
    if (suffix.isEmpty) {
      return const [];
    }
    final rows = await db.query(
      DatabaseConstants.tableEmpleados,
      where: '${DatabaseConstants.colCedula} LIKE ?',
      whereArgs: ['%$suffix'],
      orderBy: '${DatabaseConstants.colNombre} ASC',
    );
    return rows.map(EmpleadoModel.fromMap).toList();
  }

  Future<EmpleadoModel> guardar(EmpleadoModel model) async {
    final db = await _appDatabase.database;
    if (model.id != null) {
      await db.update(
        DatabaseConstants.tableEmpleados,
        model.toMap(),
        where: '${DatabaseConstants.colId} = ?',
        whereArgs: [model.id],
      );
      return model;
    }

    final id = await db.insert(
      DatabaseConstants.tableEmpleados,
      model.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return EmpleadoModel(
      id: id,
      cedula: model.cedula,
      nombre: model.nombre,
      puestoTrabajo: model.puestoTrabajo,
      estado: model.estado,
    );
  }

  /// Inserta o actualiza un lote de empleados dentro de una transacción única.
  ///
  /// Preserva `id` y `estado` de registros existentes para no afectar relaciones
  /// futuras con la tabla `llegadas`.
  Future<({int insertados, int actualizados, int sinCambios})> importarLote(
    List<EmpleadoModel> models,
  ) async {
    final db = await _appDatabase.database;
    var insertados = 0;
    var actualizados = 0;
    var sinCambios = 0;

    await db.transaction((txn) async {
      for (final model in models) {
        final existingRows = await txn.query(
          DatabaseConstants.tableEmpleados,
          columns: [
            DatabaseConstants.colId,
            DatabaseConstants.colNombre,
            DatabaseConstants.colPuestoTrabajo,
          ],
          where: '${DatabaseConstants.colCedula} = ?',
          whereArgs: [model.cedula],
          limit: 1,
        );

        if (existingRows.isEmpty) {
          await txn.insert(
            DatabaseConstants.tableEmpleados,
            model.toMap(),
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
          insertados++;
          continue;
        }

        final existing = existingRows.first;
        final existingNombre = existing[DatabaseConstants.colNombre] as String?;
        final existingPuesto =
            existing[DatabaseConstants.colPuestoTrabajo] as String?;

        if (existingNombre != model.nombre ||
            existingPuesto != model.puestoTrabajo) {
          await txn.update(
            DatabaseConstants.tableEmpleados,
            {
              DatabaseConstants.colNombre: model.nombre,
              DatabaseConstants.colPuestoTrabajo: model.puestoTrabajo,
            },
            where: '${DatabaseConstants.colId} = ?',
            whereArgs: [existing[DatabaseConstants.colId]],
          );
          actualizados++;
        } else {
          sinCambios++;
        }
      }
    });

    return (
      insertados: insertados,
      actualizados: actualizados,
      sinCambios: sinCambios,
    );
  }

  Future<void> actualizarEstado(int empleadoId, String estado) async {
    final db = await _appDatabase.database;
    await db.update(
      DatabaseConstants.tableEmpleados,
      {DatabaseConstants.colEstado: estado},
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [empleadoId],
    );
  }

  Future<int> contarLlegadasDeEmpleado(int empleadoId) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM ${DatabaseConstants.tableLlegadas} '
      'WHERE ${DatabaseConstants.colEmpleadoId} = ?',
      [empleadoId],
    );
    return (rows.first['total'] as int?) ?? 0;
  }

  Future<void> eliminar(int empleadoId) async {
    final db = await _appDatabase.database;
    await db.delete(
      DatabaseConstants.tableEmpleados,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [empleadoId],
    );
  }

  Future<List<String>> obtenerPuestosExistentes() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery('''
      SELECT DISTINCT ${DatabaseConstants.colPuestoTrabajo} AS puesto
      FROM ${DatabaseConstants.tableEmpleados}
      WHERE ${DatabaseConstants.colPuestoTrabajo} IS NOT NULL
        AND TRIM(${DatabaseConstants.colPuestoTrabajo}) != ''
      ORDER BY ${DatabaseConstants.colPuestoTrabajo} ASC
    ''');
    return rows.map((row) => row['puesto']).whereType<String>().toList();
  }

  Future<int> contar() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM ${DatabaseConstants.tableEmpleados}',
    );
    return (rows.first['total'] as int?) ?? 0;
  }
}

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../../core/constants/database_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/errors/app_exception.dart';
import '../../../domain/entities/llegada_detalle.dart';
import '../../models/empleado_model.dart';
import '../../models/llegada_model.dart';

/// Fuente de datos local SQLite para la tabla `llegadas`.
class LlegadaLocalDatasource {
  const LlegadaLocalDatasource(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<LlegadaModel>> obtenerPorFecha(String fecha) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableLlegadas,
      where: '${DatabaseConstants.colFecha} = ?',
      whereArgs: [fecha.trim()],
      orderBy: '${DatabaseConstants.colHora} DESC',
    );
    return rows.map(LlegadaModel.fromMap).toList();
  }

  Future<List<LlegadaDetalle>> obtenerDetallePorFecha(String fecha) {
    return obtenerHistorial(fecha: fecha);
  }

  Future<List<LlegadaDetalle>> obtenerHistorial({
    String? fecha,
    String? filtroTexto,
  }) async {
    final db = await _appDatabase.database;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    final fechaLimpia = fecha?.trim();
    if (fechaLimpia != null && fechaLimpia.isNotEmpty) {
      whereClauses.add('l.${DatabaseConstants.colFecha} = ?');
      whereArgs.add(fechaLimpia);
    }

    final filtroLimpio = filtroTexto?.trim();
    if (filtroLimpio != null && filtroLimpio.isNotEmpty) {
      final upperPattern = '%${filtroLimpio.toUpperCase()}%';
      final rawPattern = '%$filtroLimpio%';
      whereClauses.add(
        '(UPPER(e.${DatabaseConstants.colNombre}) LIKE ? '
        'OR e.${DatabaseConstants.colCedula} LIKE ? '
        "OR UPPER(COALESCE(e.${DatabaseConstants.colPuestoTrabajo}, '')) LIKE ?)",
      );
      whereArgs.addAll([upperPattern, rawPattern, upperPattern]);
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        l.${DatabaseConstants.colId} AS l_id,
        l.${DatabaseConstants.colEmpleadoId} AS l_empleado_id,
        l.${DatabaseConstants.colFecha} AS l_fecha,
        l.${DatabaseConstants.colHora} AS l_hora,
        l.${DatabaseConstants.colFechaHora} AS l_fecha_hora,
        l.${DatabaseConstants.colMetodo} AS l_metodo,
        e.${DatabaseConstants.colId} AS e_id,
        e.${DatabaseConstants.colCedula} AS e_cedula,
        e.${DatabaseConstants.colNombre} AS e_nombre,
        e.${DatabaseConstants.colPuestoTrabajo} AS e_puesto_trabajo,
        e.${DatabaseConstants.colEstado} AS e_estado
      FROM ${DatabaseConstants.tableLlegadas} l
      INNER JOIN ${DatabaseConstants.tableEmpleados} e
        ON e.${DatabaseConstants.colId} = l.${DatabaseConstants.colEmpleadoId}
      $whereSql
      ORDER BY l.${DatabaseConstants.colFecha} DESC,
               l.${DatabaseConstants.colHora} DESC,
               l.${DatabaseConstants.colId} DESC
    ''', whereArgs);

    return rows.map(_mapDetalleRow).toList();
  }

  LlegadaDetalle _mapDetalleRow(Map<String, Object?> row) {
    final llegada = LlegadaModel.fromMap({
      DatabaseConstants.colId: row['l_id'],
      DatabaseConstants.colEmpleadoId: row['l_empleado_id'],
      DatabaseConstants.colFecha: row['l_fecha'],
      DatabaseConstants.colHora: row['l_hora'],
      DatabaseConstants.colFechaHora: row['l_fecha_hora'],
      DatabaseConstants.colMetodo: row['l_metodo'],
    }).toEntity();

    final empleado = EmpleadoModel.fromMap({
      DatabaseConstants.colId: row['e_id'],
      DatabaseConstants.colCedula: row['e_cedula'],
      DatabaseConstants.colNombre: row['e_nombre'],
      DatabaseConstants.colPuestoTrabajo: row['e_puesto_trabajo'],
      DatabaseConstants.colEstado: row['e_estado'],
    }).toEntity();

    return LlegadaDetalle(llegada: llegada, empleado: empleado);
  }

  Future<List<LlegadaModel>> buscarPorEmpleadoYFecha(
    int empleadoId,
    String fecha,
  ) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      DatabaseConstants.tableLlegadas,
      where:
          '${DatabaseConstants.colEmpleadoId} = ? AND ${DatabaseConstants.colFecha} = ?',
      whereArgs: [empleadoId, fecha.trim()],
      orderBy: '${DatabaseConstants.colHora} ASC',
    );
    return rows.map(LlegadaModel.fromMap).toList();
  }

  Future<LlegadaModel> registrar(LlegadaModel model) async {
    final db = await _appDatabase.database;
    final id = await db.insert(
      DatabaseConstants.tableLlegadas,
      model.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return LlegadaModel(
      id: id,
      empleadoId: model.empleadoId,
      fecha: model.fecha,
      hora: model.hora,
      fechaHora: model.fechaHora,
      metodo: model.metodo,
    );
  }

  Future<LlegadaModel> actualizar(LlegadaModel model) async {
    final id = model.id;
    if (id == null) {
      throw const AppDatabaseException(
        'No se puede actualizar una llegada sin identificador.',
      );
    }

    final db = await _appDatabase.database;
    final updated = await db.update(
      DatabaseConstants.tableLlegadas,
      {
        DatabaseConstants.colEmpleadoId: model.empleadoId,
        DatabaseConstants.colFecha: model.fecha,
        DatabaseConstants.colHora: model.hora,
        DatabaseConstants.colFechaHora: model.fechaHora,
        DatabaseConstants.colMetodo: model.metodo,
      },
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [id],
    );
    if (updated == 0) {
      throw const AppDatabaseException(
        'No se encontró el registro de llegada para actualizar.',
      );
    }
    return model;
  }

  Future<void> eliminar(int llegadaId) async {
    final db = await _appDatabase.database;
    final deleted = await db.delete(
      DatabaseConstants.tableLlegadas,
      where: '${DatabaseConstants.colId} = ?',
      whereArgs: [llegadaId],
    );
    if (deleted == 0) {
      throw const AppDatabaseException(
        'No se encontró el registro de llegada para eliminar.',
      );
    }
  }

  Future<int> contar() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM ${DatabaseConstants.tableLlegadas}',
    );
    return (rows.first['total'] as int?) ?? 0;
  }
}

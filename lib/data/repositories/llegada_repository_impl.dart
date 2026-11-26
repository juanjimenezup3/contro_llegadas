import '../../core/errors/app_exception.dart';
import '../../domain/entities/llegada.dart';
import '../../domain/entities/llegada_detalle.dart';
import '../../domain/repositories/llegada_repository.dart';
import '../datasources/local/llegada_local_datasource.dart';
import '../models/llegada_model.dart';

/// Implementación local de [LlegadaRepository] respaldada por SQLite.
class LlegadaRepositoryImpl implements LlegadaRepository {
  const LlegadaRepositoryImpl(this._localDatasource);

  final LlegadaLocalDatasource _localDatasource;

  @override
  Future<List<Llegada>> obtenerPorFecha(String fecha) async {
    try {
      final models = await _localDatasource.obtenerPorFecha(fecha);
      return models.map((model) => model.toEntity()).toList();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al consultar las llegadas por fecha.',
        cause: error,
      );
    }
  }

  @override
  Future<List<LlegadaDetalle>> obtenerDetallePorFecha(String fecha) async {
    try {
      return await _localDatasource.obtenerDetallePorFecha(fecha);
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al consultar el detalle de llegadas por fecha.',
        cause: error,
      );
    }
  }

  @override
  Future<List<LlegadaDetalle>> obtenerHistorial({
    String? fecha,
    String? filtroTexto,
  }) async {
    try {
      return await _localDatasource.obtenerHistorial(
        fecha: fecha,
        filtroTexto: filtroTexto,
      );
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al consultar el historial de llegadas.',
        cause: error,
      );
    }
  }

  @override
  Future<List<Llegada>> buscarPorEmpleadoYFecha(
    int empleadoId,
    String fecha,
  ) async {
    try {
      final models = await _localDatasource.buscarPorEmpleadoYFecha(
        empleadoId,
        fecha,
      );
      return models.map((model) => model.toEntity()).toList();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al verificar llegadas previas del empleado.',
        cause: error,
      );
    }
  }

  @override
  Future<Llegada> registrar(Llegada llegada) async {
    try {
      final saved = await _localDatasource.registrar(
        LlegadaModel.fromEntity(llegada),
      );
      return saved.toEntity();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al registrar la llegada en la base de datos local.',
        cause: error,
      );
    }
  }

  @override
  Future<Llegada> actualizar(Llegada llegada) async {
    try {
      final updated = await _localDatasource.actualizar(
        LlegadaModel.fromEntity(llegada),
      );
      return updated.toEntity();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al actualizar la llegada en la base de datos local.',
        cause: error,
      );
    }
  }

  @override
  Future<void> eliminar(int llegadaId) async {
    try {
      await _localDatasource.eliminar(llegadaId);
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al eliminar la llegada de la base de datos local.',
        cause: error,
      );
    }
  }

  @override
  Future<int> contar() async {
    try {
      return await _localDatasource.contar();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al contar las llegadas registradas.',
        cause: error,
      );
    }
  }
}

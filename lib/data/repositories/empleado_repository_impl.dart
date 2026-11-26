import '../../core/errors/app_exception.dart';
import '../../domain/entities/empleado.dart';
import '../../domain/entities/resultado_importacion.dart';
import '../../domain/repositories/empleado_repository.dart';
import '../datasources/local/empleado_local_datasource.dart';
import '../models/empleado_model.dart';

/// Implementación local de [EmpleadoRepository] respaldada por SQLite.
class EmpleadoRepositoryImpl implements EmpleadoRepository {
  const EmpleadoRepositoryImpl(this._localDatasource);

  final EmpleadoLocalDatasource _localDatasource;

  @override
  Future<List<Empleado>> obtenerTodos() async {
    try {
      final models = await _localDatasource.obtenerTodos();
      return models.map((model) => model.toEntity()).toList();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al consultar la lista de empleados.',
        cause: error,
      );
    }
  }

  @override
  Future<Empleado?> buscarPorCedula(String cedula) async {
    try {
      final model = await _localDatasource.buscarPorCedula(cedula);
      return model?.toEntity();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al buscar empleado por cédula.',
        cause: error,
      );
    }
  }

  @override
  Future<List<Empleado>> buscarPorUltimos4(String ultimos4) async {
    try {
      final models = await _localDatasource.buscarPorUltimos4(ultimos4);
      return models.map((model) => model.toEntity()).toList();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al buscar empleados por últimos cuatro dígitos.',
        cause: error,
      );
    }
  }

  @override
  Future<Empleado> guardar(Empleado empleado) async {
    try {
      final saved = await _localDatasource.guardar(
        EmpleadoModel.fromEntity(empleado),
      );
      return saved.toEntity();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al guardar el empleado en la base de datos local.',
        cause: error,
      );
    }
  }

  @override
  Future<void> actualizarEstado(int empleadoId, EstadoEmpleado estado) async {
    try {
      await _localDatasource.actualizarEstado(empleadoId, estado.codigo);
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al actualizar el estado del empleado.',
        cause: error,
      );
    }
  }

  @override
  Future<int> contarLlegadasDeEmpleado(int empleadoId) async {
    try {
      return await _localDatasource.contarLlegadasDeEmpleado(empleadoId);
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al contar las llegadas del empleado.',
        cause: error,
      );
    }
  }

  @override
  Future<void> eliminar(int empleadoId) async {
    try {
      await _localDatasource.eliminar(empleadoId);
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al eliminar el empleado de la base de datos local.',
        cause: error,
      );
    }
  }

  @override
  Future<List<String>> obtenerPuestosExistentes() async {
    try {
      return await _localDatasource.obtenerPuestosExistentes();
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al consultar los puestos de trabajo existentes.',
        cause: error,
      );
    }
  }

  @override
  Future<ResultadoImportacion> importarLote(
    List<Empleado> empleados, {
    String rutaArchivo = '',
  }) async {
    try {
      final models = empleados.map(EmpleadoModel.fromEntity).toList();
      final result = await _localDatasource.importarLote(models);
      return ResultadoImportacion(
        totalLeidos: empleados.length,
        insertados: result.insertados,
        actualizados: result.actualizados,
        sinCambios: result.sinCambios,
        rutaArchivo: rutaArchivo,
      );
    } catch (error) {
      if (error is AppDatabaseException) rethrow;
      throw AppDatabaseException(
        'Error al importar el lote de empleados en SQLite.',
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
        'Error al contar los empleados registrados.',
        cause: error,
      );
    }
  }
}

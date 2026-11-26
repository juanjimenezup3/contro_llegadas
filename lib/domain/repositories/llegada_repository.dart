import '../entities/llegada.dart';
import '../entities/llegada_detalle.dart';

/// Contrato de acceso a los registros de llegadas almacenados localmente.
abstract interface class LlegadaRepository {
  /// Obtiene todas las llegadas registradas para una fecha (`YYYY-MM-DD`).
  Future<List<Llegada>> obtenerPorFecha(String fecha);

  /// Obtiene las llegadas de una fecha junto con la información de cada empleado.
  Future<List<LlegadaDetalle>> obtenerDetallePorFecha(String fecha);

  /// Consulta el historial de llegadas aplicando filtros opcionales de fecha y texto.
  Future<List<LlegadaDetalle>> obtenerHistorial({
    String? fecha,
    String? filtroTexto,
  });

  /// Busca llegadas de un empleado en una fecha específica para control de duplicados.
  Future<List<Llegada>> buscarPorEmpleadoYFecha(int empleadoId, String fecha);

  /// Persiste una nueva llegada y retorna el registro con su `id` asignado.
  Future<Llegada> registrar(Llegada llegada);

  /// Actualiza los datos de una llegada existente.
  Future<Llegada> actualizar(Llegada llegada);

  /// Elimina permanentemente un registro de llegada por su [llegadaId].
  Future<void> eliminar(int llegadaId);

  /// Retorna el total histórico de llegadas registradas.
  Future<int> contar();
}

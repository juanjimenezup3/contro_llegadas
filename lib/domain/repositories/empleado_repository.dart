import '../entities/empleado.dart';
import '../entities/resultado_importacion.dart';

/// Contrato de acceso a los datos de empleados almacenados localmente.
abstract interface class EmpleadoRepository {
  /// Obtiene todos los empleados ordenados por nombre.
  Future<List<Empleado>> obtenerTodos();

  /// Busca un empleado por su número exacto de cédula.
  Future<Empleado?> buscarPorCedula(String cedula);

  /// Busca empleados cuya cédula finalice con los cuatro dígitos indicados.
  Future<List<Empleado>> buscarPorUltimos4(String ultimos4);

  /// Inserta o actualiza un empleado y retorna el registro persistido.
  Future<Empleado> guardar(Empleado empleado);

  /// Actualiza el estado (`ACTIVO` o `INACTIVO`) de un empleado existente.
  Future<void> actualizarEstado(int empleadoId, EstadoEmpleado estado);

  /// Cuenta cuántas llegadas tiene registradas un empleado.
  Future<int> contarLlegadasDeEmpleado(int empleadoId);

  /// Elimina un empleado por su [empleadoId].
  Future<void> eliminar(int empleadoId);

  /// Retorna la lista ordenada de puestos de trabajo distintos registrados.
  Future<List<String>> obtenerPuestosExistentes();

  /// Importa un lote de empleados de forma idempotente preservando `id` y `estado`.
  Future<ResultadoImportacion> importarLote(
    List<Empleado> empleados, {
    String rutaArchivo = '',
  });

  /// Retorna el total de empleados registrados.
  Future<int> contar();
}

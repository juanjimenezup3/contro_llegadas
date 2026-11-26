import '../../core/errors/app_exception.dart';
import '../../core/utils/text_normalizer.dart';
import '../entities/empleado.dart';
import '../entities/resultado_eliminacion_empleado.dart';
import '../repositories/empleado_repository.dart';

/// Caso de uso para listar, crear, editar, cambiar estado y eliminar empleados locales.
class GestionarEmpleadosUseCase {
  const GestionarEmpleadosUseCase({
    required EmpleadoRepository empleadoRepository,
  }) : _empleadoRepository = empleadoRepository;

  final EmpleadoRepository _empleadoRepository;

  /// Lista empleados filtrando opcionalmente por texto (nombre/cédula/puesto) y estado.
  Future<List<Empleado>> listar({
    String? filtroTexto,
    EstadoEmpleado? filtroEstado,
  }) async {
    final empleados = await _empleadoRepository.obtenerTodos();
    final query = (filtroTexto ?? '').trim().toUpperCase();

    return empleados.where((empleado) {
      if (filtroEstado != null && empleado.estado != filtroEstado) {
        return false;
      }
      if (query.isEmpty) {
        return true;
      }
      final nombreMatch = empleado.nombre.toUpperCase().contains(query);
      final cedulaMatch = empleado.cedula.contains(query);
      final puestoMatch =
          (empleado.puestoTrabajo ?? '').toUpperCase().contains(query);
      return nombreMatch || cedulaMatch || puestoMatch;
    }).toList();
  }

  /// Crea un nuevo empleado validando formato y unicidad de cédula.
  Future<Empleado> crear({
    required String cedula,
    required String nombre,
    String? puestoTrabajo,
    EstadoEmpleado estado = EstadoEmpleado.activo,
  }) async {
    final datos = _validarYNormalizar(
      cedula: cedula,
      nombre: nombre,
      puestoTrabajo: puestoTrabajo,
    );

    final existente = await _empleadoRepository.buscarPorCedula(datos.cedula);
    if (existente != null) {
      throw AppException(
        'Ya existe un empleado con la cédula ${datos.cedula} (${existente.nombre}).',
      );
    }

    return _empleadoRepository.guardar(
      Empleado(
        cedula: datos.cedula,
        nombre: datos.nombre,
        puestoTrabajo: datos.puestoTrabajo,
        estado: estado,
      ),
    );
  }

  /// Actualiza los datos de un empleado existente preservando su `id`.
  Future<Empleado> actualizar({
    required Empleado original,
    required String cedula,
    required String nombre,
    String? puestoTrabajo,
    required EstadoEmpleado estado,
  }) async {
    final empleadoId = original.id;
    if (empleadoId == null) {
      throw const AppException('El empleado no tiene un identificador válido.');
    }

    final datos = _validarYNormalizar(
      cedula: cedula,
      nombre: nombre,
      puestoTrabajo: puestoTrabajo,
    );

    final existente = await _empleadoRepository.buscarPorCedula(datos.cedula);
    if (existente != null && existente.id != empleadoId) {
      throw AppException(
        'Ya existe otro empleado con la cédula ${datos.cedula} (${existente.nombre}).',
      );
    }

    return _empleadoRepository.guardar(
      Empleado(
        id: empleadoId,
        cedula: datos.cedula,
        nombre: datos.nombre,
        puestoTrabajo: datos.puestoTrabajo,
        estado: estado,
      ),
    );
  }

  /// Actualiza el estado (`ACTIVO` / `INACTIVO`) de un empleado existente.
  Future<void> cambiarEstado(Empleado empleado, EstadoEmpleado nuevoEstado) {
    final empleadoId = empleado.id;
    if (empleadoId == null) {
      throw ArgumentError('El empleado debe tener un id asignado.');
    }
    return _empleadoRepository.actualizarEstado(empleadoId, nuevoEstado);
  }

  /// Elimina un empleado si no tiene llegadas registradas; en caso contrario bloquea.
  Future<ResultadoEliminacionEmpleado> eliminar(Empleado empleado) async {
    final empleadoId = empleado.id;
    if (empleadoId == null) {
      throw const AppException('El empleado no tiene un identificador válido.');
    }

    final totalLlegadas =
        await _empleadoRepository.contarLlegadasDeEmpleado(empleadoId);
    if (totalLlegadas > 0) {
      return EliminacionBloqueadaPorHistorial(totalLlegadas: totalLlegadas);
    }

    await _empleadoRepository.eliminar(empleadoId);
    return const EliminacionExitosa();
  }

  /// Obtiene los puestos de trabajo distintos registrados para sugerencias en el formulario.
  Future<List<String>> obtenerPuestosDisponibles() {
    return _empleadoRepository.obtenerPuestosExistentes();
  }

  ({String cedula, String nombre, String? puestoTrabajo}) _validarYNormalizar({
    required String cedula,
    required String nombre,
    String? puestoTrabajo,
  }) {
    final cedulaSinSeparadores = cedula.replaceAll(RegExp(r'[.\s]'), '');
    final cedulaLimpia = TextNormalizer.normalizeCedula(cedulaSinSeparadores);
    if (cedulaLimpia.length < 5 || cedulaLimpia.length > 15) {
      throw const AppException(
        'La cédula debe tener entre 5 y 15 dígitos numéricos.',
      );
    }

    final nombreLimpio = TextNormalizer.normalizeName(nombre).toUpperCase();
    if (nombreLimpio.isEmpty) {
      throw const AppException('El nombre completo es obligatorio.');
    }

    final puestoRaw = TextNormalizer.normalizeName(puestoTrabajo ?? '');
    final puestoLimpio = puestoRaw.isEmpty ? null : puestoRaw.toUpperCase();

    return (
      cedula: cedulaLimpia,
      nombre: nombreLimpio,
      puestoTrabajo: puestoLimpio,
    );
  }
}

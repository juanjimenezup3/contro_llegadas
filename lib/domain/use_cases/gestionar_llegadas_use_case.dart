import '../../core/errors/app_exception.dart';
import '../entities/empleado.dart';
import '../entities/llegada.dart';
import '../entities/metodo_registro.dart';
import '../repositories/empleado_repository.dart';
import '../repositories/llegada_repository.dart';

/// Caso de uso CRUD para crear manualmente, editar y eliminar registros de llegada.
class GestionarLlegadasUseCase {
  const GestionarLlegadasUseCase({
    required LlegadaRepository llegadaRepository,
    required EmpleadoRepository empleadoRepository,
  })  : _llegadaRepository = llegadaRepository,
        _empleadoRepository = empleadoRepository;

  static final RegExp _fechaRegex = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
  static final RegExp _horaRegex =
      RegExp(r'^([01]\d|2[0-3]):([0-5]\d)(?::([0-5]\d))?$');

  final LlegadaRepository _llegadaRepository;
  final EmpleadoRepository _empleadoRepository;

  /// Lista los empleados disponibles para asociar o reasignar una llegada.
  Future<List<Empleado>> listarEmpleados() {
    return _empleadoRepository.obtenerTodos();
  }

  /// Crea manualmente un registro de llegada validando formato y unicidad diaria.
  Future<Llegada> crearManual({
    required int empleadoId,
    required String fecha,
    required String hora,
    required MetodoRegistro metodo,
  }) async {
    await _verificarEmpleadoExiste(empleadoId);
    final fechaNorm = _validarYNormalizarFecha(fecha);
    final horaNorm = _validarYNormalizarHora(hora);

    final existentes = await _llegadaRepository.buscarPorEmpleadoYFecha(
      empleadoId,
      fechaNorm,
    );
    if (existentes.isNotEmpty) {
      throw AppValidationException(
        'El empleado ya tiene una llegada registrada el $fechaNorm.',
      );
    }

    return _llegadaRepository.registrar(
      Llegada(
        empleadoId: empleadoId,
        fecha: fechaNorm,
        hora: horaNorm,
        fechaHora: '$fechaNorm $horaNorm',
        metodo: metodo,
      ),
    );
  }

  /// Actualiza los datos de una llegada existente validando fecha, hora y unicidad diaria.
  Future<Llegada> actualizar({
    required int llegadaId,
    required int empleadoId,
    required String fecha,
    required String hora,
    required MetodoRegistro metodo,
  }) async {
    await _verificarEmpleadoExiste(empleadoId);
    final fechaNorm = _validarYNormalizarFecha(fecha);
    final horaNorm = _validarYNormalizarHora(hora);

    final existentes = await _llegadaRepository.buscarPorEmpleadoYFecha(
      empleadoId,
      fechaNorm,
    );
    final conflicto = existentes.any((item) => item.id != llegadaId);
    if (conflicto) {
      throw AppValidationException(
        'El empleado ya tiene otra llegada registrada el $fechaNorm.',
      );
    }

    return _llegadaRepository.actualizar(
      Llegada(
        id: llegadaId,
        empleadoId: empleadoId,
        fecha: fechaNorm,
        hora: horaNorm,
        fechaHora: '$fechaNorm $horaNorm',
        metodo: metodo,
      ),
    );
  }

  /// Elimina permanentemente una llegada identificada por [llegadaId].
  Future<void> eliminar(int llegadaId) {
    return _llegadaRepository.eliminar(llegadaId);
  }

  Future<void> _verificarEmpleadoExiste(int empleadoId) async {
    final empleados = await _empleadoRepository.obtenerTodos();
    final existe = empleados.any((e) => e.id == empleadoId);
    if (!existe) {
      throw const AppValidationException(
        'El empleado seleccionado no existe en la base de datos.',
      );
    }
  }

  String _validarYNormalizarFecha(String raw) {
    final limpia = raw.trim();
    final match = _fechaRegex.firstMatch(limpia);
    if (match == null) {
      throw const AppValidationException(
        'Ingrese la fecha en formato YYYY-MM-DD (ej: 2026-11-25).',
      );
    }

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      throw const AppValidationException('La fecha ingresada no es válida.');
    }

    return limpia;
  }

  String _validarYNormalizarHora(String raw) {
    final limpia = raw.trim();
    final match = _horaRegex.firstMatch(limpia);
    if (match == null) {
      throw const AppValidationException(
        'Ingrese la hora en formato 24h HH:mm o HH:mm:ss (ej: 07:30:00).',
      );
    }

    final hh = match.group(1)!;
    final mm = match.group(2)!;
    final ss = match.group(3) ?? '00';
    return '$hh:$mm:$ss';
  }
}

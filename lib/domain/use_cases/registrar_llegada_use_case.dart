import '../../core/utils/date_time_formatter.dart';
import '../../core/utils/lector_cedula_parser.dart';
import '../entities/empleado.dart';
import '../entities/llegada.dart';
import '../entities/metodo_registro.dart';
import '../entities/resultado_registro_llegada.dart';
import '../repositories/empleado_repository.dart';
import '../repositories/llegada_repository.dart';

/// Caso de uso encargado de identificar al empleado y registrar su llegada diaria.
class RegistrarLlegadaUseCase {
  RegistrarLlegadaUseCase({
    required EmpleadoRepository empleadoRepository,
    required LlegadaRepository llegadaRepository,
    DateTime Function()? nowProvider,
  })  : _empleadoRepository = empleadoRepository,
        _llegadaRepository = llegadaRepository,
        _nowProvider = nowProvider ?? DateTime.now;

  static final RegExp _manualSeparatorsRegex = RegExp(r'[.\s]');
  static final RegExp _digitsOnlyRegex = RegExp(r'^\d+$');

  final EmpleadoRepository _empleadoRepository;
  final LlegadaRepository _llegadaRepository;
  final DateTime Function() _nowProvider;

  /// Busca sugerencias en vivo mientras se digita la cédula o los últimos 4 dígitos.
  Future<List<Empleado>> buscarSugerencias(
    String entradaRaw, {
    int limite = 6,
  }) async {
    final rawTrimmed = entradaRaw.trim();
    if (rawTrimmed.isEmpty || LectorCedulaParser.esPayloadLector(rawTrimmed)) {
      return const [];
    }

    final digits = rawTrimmed.replaceAll(_manualSeparatorsRegex, '');
    if (digits.length < 3 || !_digitsOnlyRegex.hasMatch(digits)) {
      return const [];
    }

    final empleados = await _empleadoRepository.obtenerTodos();
    final matches = <({int priority, Empleado empleado})>[];

    for (final empleado in empleados) {
      final cedula = empleado.cedula;
      final int? priority;
      if (cedula == digits) {
        priority = 0;
      } else if (cedula.endsWith(digits)) {
        priority = 1;
      } else if (cedula.startsWith(digits)) {
        priority = 2;
      } else if (cedula.contains(digits)) {
        priority = 3;
      } else {
        priority = null;
      }

      if (priority != null) {
        matches.add((priority: priority, empleado: empleado));
      }
    }

    matches.sort((a, b) {
      final prioCmp = a.priority.compareTo(b.priority);
      if (prioCmp != 0) return prioCmp;
      final aActivo = a.empleado.estado == EstadoEmpleado.activo ? 0 : 1;
      final bActivo = b.empleado.estado == EstadoEmpleado.activo ? 0 : 1;
      final estadoCmp = aActivo.compareTo(bActivo);
      if (estadoCmp != 0) return estadoCmp;
      return a.empleado.nombre.compareTo(b.empleado.nombre);
    });

    return matches.take(limite).map((m) => m.empleado).toList();
  }

  /// Identifica al empleado por lectura de lector USB 2D, cédula completa o últimos 4 dígitos.
  ///
  /// Si los últimos 4 dígitos coinciden con más de un empleado, retorna
  /// [MultiplesCoincidencias] sin registrar automáticamente.
  Future<ResultadoRegistroLlegada> registrarPorEntrada(String entradaRaw) async {
    final rawTrimmed = entradaRaw.trim();
    if (rawTrimmed.isEmpty) {
      return const EntradaInvalida(
        mensaje:
            'Digite la cédula completa, los últimos 4 dígitos o escanee con el lector.',
      );
    }

    if (LectorCedulaParser.esPayloadLector(rawTrimmed)) {
      return _registrarPorLectorUsb(rawTrimmed);
    }

    final entrada = rawTrimmed.replaceAll(_manualSeparatorsRegex, '');
    if (!_digitsOnlyRegex.hasMatch(entrada)) {
      return const EntradaInvalida(
        mensaje: 'Ingrese únicamente números o utilice el lector de cédulas.',
      );
    }

    if (entrada.length < 4) {
      return const EntradaInvalida(
        mensaje: 'Ingrese al menos los últimos 4 dígitos de la cédula.',
      );
    }

    if (entrada.length == 4) {
      final coincidencias = await _empleadoRepository.buscarPorUltimos4(entrada);
      if (coincidencias.isEmpty) {
        return EmpleadoNoEncontrado(criterio: entrada);
      }
      if (coincidencias.length > 1) {
        return MultiplesCoincidencias(
          criterio: entrada,
          candidatos: coincidencias,
        );
      }
      return registrarParaEmpleado(
        coincidencias.first,
        MetodoRegistro.ultimos4,
      );
    }

    final empleado = await _empleadoRepository.buscarPorCedula(entrada);
    if (empleado == null) {
      return EmpleadoNoEncontrado(criterio: entrada);
    }

    return registrarParaEmpleado(empleado, MetodoRegistro.cedula);
  }

  Future<ResultadoRegistroLlegada> _registrarPorLectorUsb(
    String rawPayload,
  ) async {
    final candidatos = LectorCedulaParser.extraerCandidatos(rawPayload);
    if (candidatos.isEmpty) {
      return const EntradaInvalida(
        mensaje:
            'No se pudo identificar un número de cédula válido en la lectura del escáner.',
      );
    }

    for (final cedula in candidatos) {
      final empleado = await _empleadoRepository.buscarPorCedula(cedula);
      if (empleado != null) {
        return registrarParaEmpleado(empleado, MetodoRegistro.escaner);
      }
    }

    return EmpleadoNoEncontrado(criterio: candidatos.first);
  }

  /// Retorna la llegada registrada hoy para [empleadoId], o `null` si aún no registra.
  Future<Llegada?> obtenerLlegadaDeHoy(int empleadoId) async {
    final fecha = DateTimeFormatter.formatDate(_nowProvider());
    final existentesHoy = await _llegadaRepository.buscarPorEmpleadoYFecha(
      empleadoId,
      fecha,
    );
    return existentesHoy.isNotEmpty ? existentesHoy.first : null;
  }

  /// Registra la llegada de un [empleado] previamente identificado aplicando
  /// validación de estado activo y control de duplicados del día.
  Future<ResultadoRegistroLlegada> registrarParaEmpleado(
    Empleado empleado,
    MetodoRegistro metodo,
  ) async {
    if (empleado.estado != EstadoEmpleado.activo) {
      return EmpleadoInactivo(empleado: empleado);
    }

    final empleadoId = empleado.id;
    if (empleadoId == null) {
      return EmpleadoNoEncontrado(criterio: empleado.cedula);
    }

    final ahora = _nowProvider();
    final fecha = DateTimeFormatter.formatDate(ahora);
    final hora = DateTimeFormatter.formatTime(ahora);
    final fechaHora = DateTimeFormatter.formatDateTime(ahora);

    final existentesHoy = await _llegadaRepository.buscarPorEmpleadoYFecha(
      empleadoId,
      fecha,
    );
    if (existentesHoy.isNotEmpty) {
      return RegistroDuplicado(
        empleado: empleado,
        llegadaExistente: existentesHoy.first,
      );
    }

    final registrada = await _llegadaRepository.registrar(
      Llegada(
        empleadoId: empleadoId,
        fecha: fecha,
        hora: hora,
        fechaHora: fechaHora,
        metodo: metodo,
      ),
    );

    return RegistroExitoso(
      empleado: empleado,
      llegada: registrada,
    );
  }
}

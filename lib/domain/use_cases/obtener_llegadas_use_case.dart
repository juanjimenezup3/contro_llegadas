import '../../core/utils/date_time_formatter.dart';
import '../entities/llegada_detalle.dart';
import '../repositories/llegada_repository.dart';

/// Caso de uso para consultar las llegadas del día actual y el historial filtrado.
class ObtenerLlegadasUseCase {
  ObtenerLlegadasUseCase({
    required LlegadaRepository llegadaRepository,
    DateTime Function()? nowProvider,
  })  : _llegadaRepository = llegadaRepository,
        _nowProvider = nowProvider ?? DateTime.now;

  final LlegadaRepository _llegadaRepository;
  final DateTime Function() _nowProvider;

  /// Obtiene las llegadas registradas en la fecha actual.
  Future<List<LlegadaDetalle>> obtenerHoy() {
    final fechaHoy = DateTimeFormatter.formatDate(_nowProvider());
    return _llegadaRepository.obtenerDetallePorFecha(fechaHoy);
  }

  /// Obtiene el historial completo o filtrado por fecha (`YYYY-MM-DD`) y texto.
  Future<List<LlegadaDetalle>> obtenerHistorial({
    String? fecha,
    String? filtroTexto,
  }) {
    return _llegadaRepository.obtenerHistorial(
      fecha: fecha,
      filtroTexto: filtroTexto,
    );
  }
}

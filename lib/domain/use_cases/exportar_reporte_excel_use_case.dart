import '../../data/datasources/local/reporte_excel_exporter.dart';
import '../entities/empleado.dart';
import '../entities/resultado_exportacion_excel.dart';
import '../repositories/empleado_repository.dart';
import 'obtener_llegadas_use_case.dart';

/// Caso de uso para exportar reportes de llegadas a un archivo Excel local.
class ExportarReporteExcelUseCase {
  ExportarReporteExcelUseCase({
    required ObtenerLlegadasUseCase obtenerLlegadasUseCase,
    required EmpleadoRepository empleadoRepository,
    ReporteExcelExporter exporter = const ReporteExcelExporter(),
    DateTime Function()? nowProvider,
  })  : _obtenerLlegadasUseCase = obtenerLlegadasUseCase,
        _empleadoRepository = empleadoRepository,
        _exporter = exporter,
        _nowProvider = nowProvider ?? DateTime.now;

  final ObtenerLlegadasUseCase _obtenerLlegadasUseCase;
  final EmpleadoRepository _empleadoRepository;
  final ReporteExcelExporter _exporter;
  final DateTime Function() _nowProvider;

  /// Exporta las llegadas filtradas por [fecha] y [filtroTexto] hacia [rutaDestino].
  Future<ResultadoExportacionExcel> exportar({
    required String rutaDestino,
    String? fecha,
    String? filtroTexto,
  }) async {
    final llegadas = await _obtenerLlegadasUseCase.obtenerHistorial(
      fecha: fecha,
      filtroTexto: filtroTexto,
    );
    final todosEmpleados = await _empleadoRepository.obtenerTodos();
    final activos = todosEmpleados
        .where((e) => e.estado == EstadoEmpleado.activo)
        .toList();

    final List<Empleado> pendientes;
    if (fecha != null && fecha.trim().isNotEmpty) {
      final llegadasIds = llegadas.map((item) => item.empleado.id).toSet();
      pendientes = activos
          .where((empleado) => !llegadasIds.contains(empleado.id))
          .toList();
    } else {
      pendientes = const [];
    }

    await _exporter.exportar(
      rutaDestino: rutaDestino,
      llegadas: llegadas,
      pendientes: pendientes,
      totalEmpleadosActivos: activos.length,
      fechaGeneracion: _nowProvider(),
      fechaFiltro: fecha,
      filtroTexto: filtroTexto,
    );

    return ResultadoExportacionExcel(
      rutaArchivo: rutaDestino,
      totalRegistros: llegadas.length,
      totalPendientes: pendientes.length,
    );
  }
}

import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path/path.dart' as p;

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/date_time_formatter.dart';
import '../../../domain/entities/empleado.dart';
import '../../../domain/entities/llegada_detalle.dart';

/// Exporta reportes de llegadas a archivos `.xlsx` locales.
class ReporteExcelExporter {
  const ReporteExcelExporter();

  static const String sheetLlegadas = 'Llegadas';
  static const String sheetResumen = 'Resumen';

  /// Construye el archivo Excel y lo guarda en [rutaDestino].
  Future<void> exportar({
    required String rutaDestino,
    required List<LlegadaDetalle> llegadas,
    required List<Empleado> pendientes,
    required int totalEmpleadosActivos,
    required DateTime fechaGeneracion,
    String? fechaFiltro,
    String? filtroTexto,
  }) async {
    final excel = Excel.createExcel();
    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != sheetLlegadas) {
      excel.rename(defaultSheet, sheetLlegadas);
    }

    final llegadasSheet = excel[sheetLlegadas];
    final resumenSheet = excel[sheetResumen];

    final fechaTexto = fechaFiltro != null
        ? DateTimeFormatter.formatDateFriendly(fechaFiltro)
        : 'Todas las fechas';
    final generacionTexto =
        '${DateTimeFormatter.formatDateFriendly(DateTimeFormatter.formatDate(fechaGeneracion))} '
        '${DateTimeFormatter.formatTime12h(DateTimeFormatter.formatTime(fechaGeneracion))}';

    llegadasSheet.appendRow([
      TextCellValue('CONTROL DE LLEGADAS - REPORTE DE ASISTENCIA'),
    ]);
    llegadasSheet.appendRow([
      TextCellValue('Periodo: $fechaTexto'),
      TextCellValue(
        filtroTexto != null && filtroTexto.trim().isNotEmpty
            ? 'Filtro: ${filtroTexto.trim()}'
            : 'Filtro: Ninguno',
      ),
      TextCellValue('Generado: $generacionTexto'),
      TextCellValue('Total registros: ${llegadas.length}'),
    ]);
    llegadasSheet.appendRow([
      TextCellValue('Fecha'),
      TextCellValue('Hora'),
      TextCellValue('Hora (12h)'),
      TextCellValue('Cédula'),
      TextCellValue('Nombre'),
      TextCellValue('Puesto de trabajo'),
      TextCellValue('Método'),
    ]);

    for (final item in llegadas) {
      llegadasSheet.appendRow([
        TextCellValue(item.llegada.fecha),
        TextCellValue(item.llegada.hora),
        TextCellValue(DateTimeFormatter.formatTime12h(item.llegada.hora)),
        TextCellValue(item.empleado.cedula),
        TextCellValue(item.empleado.nombre),
        TextCellValue(item.empleado.puestoTrabajo ?? ''),
        TextCellValue(item.llegada.metodo.codigo),
      ]);
    }

    resumenSheet.appendRow([
      TextCellValue('RESUMEN DEL REPORTE'),
    ]);
    resumenSheet.appendRow([
      TextCellValue('Periodo consultado'),
      TextCellValue(fechaTexto),
    ]);
    resumenSheet.appendRow([
      TextCellValue('Generado'),
      TextCellValue(generacionTexto),
    ]);
    resumenSheet.appendRow([
      TextCellValue('Empleados activos'),
      IntCellValue(totalEmpleadosActivos),
    ]);
    resumenSheet.appendRow([
      TextCellValue('Llegadas registradas'),
      IntCellValue(llegadas.length),
    ]);

    if (fechaFiltro != null) {
      resumenSheet.appendRow([
        TextCellValue('Pendientes sin llegada en la fecha'),
        IntCellValue(pendientes.length),
      ]);
      resumenSheet.appendRow([]);
      resumenSheet.appendRow([
        TextCellValue('EMPLEADOS ACTIVOS SIN REGISTRO EN LA FECHA'),
      ]);
      resumenSheet.appendRow([
        TextCellValue('Cédula'),
        TextCellValue('Nombre'),
        TextCellValue('Puesto de trabajo'),
      ]);
      for (final empleado in pendientes) {
        resumenSheet.appendRow([
          TextCellValue(empleado.cedula),
          TextCellValue(empleado.nombre),
          TextCellValue(empleado.puestoTrabajo ?? ''),
        ]);
      }
    }

    final bytes = excel.encode();
    if (bytes == null) {
      throw const AppException('No fue posible generar los bytes del Excel.');
    }

    final outputFile = File(rutaDestino);
    final parentDir = Directory(p.dirname(outputFile.path));
    if (!await parentDir.exists()) {
      await parentDir.create(recursive: true);
    }
    await outputFile.writeAsBytes(bytes, flush: true);
  }
}

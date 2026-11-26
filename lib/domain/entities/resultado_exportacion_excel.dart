/// Resumen del archivo Excel de reporte generado localmente.
class ResultadoExportacionExcel {
  const ResultadoExportacionExcel({
    required this.rutaArchivo,
    required this.totalRegistros,
    required this.totalPendientes,
  });

  final String rutaArchivo;
  final int totalRegistros;
  final int totalPendientes;
}

/// Resumen del resultado de una importación masiva de empleados.
class ResultadoImportacion {
  const ResultadoImportacion({
    required this.totalLeidos,
    required this.insertados,
    required this.actualizados,
    required this.sinCambios,
    required this.rutaArchivo,
  });

  final int totalLeidos;
  final int insertados;
  final int actualizados;
  final int sinCambios;
  final String rutaArchivo;
}

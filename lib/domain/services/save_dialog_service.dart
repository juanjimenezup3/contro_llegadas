/// Contrato para seleccionar rutas locales donde guardar archivos generados.
abstract interface class SaveDialogService {
  /// Retorna la carpeta predeterminada de reportes y la crea si no existe.
  Future<String> obtenerCarpetaReportesPorDefecto();

  /// Abre el diálogo nativo para elegir dónde guardar un archivo `.xlsx`.
  Future<String?> seleccionarRutaGuardarExcel({
    required String defaultFileName,
    String? initialDirectory,
  });

  /// Retorna la carpeta predeterminada de respaldos SQLite y la crea si no existe.
  Future<String> obtenerCarpetaRespaldosPorDefecto();

  /// Abre el diálogo nativo para elegir dónde guardar una copia `.db`.
  Future<String?> seleccionarRutaGuardarRespaldo({
    required String defaultFileName,
    String? initialDirectory,
  });
}

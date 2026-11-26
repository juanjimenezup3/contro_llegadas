/// Metadatos de una copia de seguridad local de la base de datos SQLite.
class CopiaSeguridadInfo {
  const CopiaSeguridadInfo({
    required this.rutaArchivo,
    required this.nombreArchivo,
    required this.fechaModificacion,
    required this.tamanoBytes,
  });

  final String rutaArchivo;
  final String nombreArchivo;
  final DateTime fechaModificacion;
  final int tamanoBytes;
}

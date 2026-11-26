import 'dart:typed_data';

/// Código de barras o QR decodificado desde una imagen local.
class ResultadoCodigoBarras {
  const ResultadoCodigoBarras({
    required this.formato,
    required this.contenido,
  });

  final String formato;
  final String contenido;
}

/// Contrato para decodificar códigos de barras (PDF417, QR, Code128) en memoria.
abstract interface class BarcodeService {
  /// Decodifica el primer código legible presente en [imageBytes], o retorna `null`.
  Future<ResultadoCodigoBarras?> decodificarImagen(
    Uint8List imageBytes, {
    double brillo = 0.0,
  });
}

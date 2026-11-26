import 'dart:typed_data';

/// Contrato para ejecutar reconocimiento óptico de caracteres (OCR) local.
abstract interface class OcrService {
  /// Extrae texto plano desde los bytes de una imagen sin guardarla en disco.
  Future<String> reconocerTexto(
    Uint8List imageBytes, {
    double brillo = 0.0,
  });
}

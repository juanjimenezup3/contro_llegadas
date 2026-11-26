import 'resultado_registro_llegada.dart';

/// Resultado completo del escaneo de una cédula mediante código de barras o OCR local.
class ResultadoEscaneoCedula {
  const ResultadoEscaneoCedula({
    this.resultadoRegistro,
    this.cedulaDetectada,
    this.formatoCodigo,
    required this.textoOcr,
    this.sinCedulaDetectada = false,
  });

  final ResultadoRegistroLlegada? resultadoRegistro;
  final String? cedulaDetectada;
  final String? formatoCodigo;
  final String textoOcr;
  final bool sinCedulaDetectada;
}

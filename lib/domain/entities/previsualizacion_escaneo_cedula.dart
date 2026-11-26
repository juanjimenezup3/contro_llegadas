import 'empleado.dart';
import 'llegada.dart';

/// Resultado no mutante de una detección con cámara para confirmar o corregir en pantalla.
class PrevisualizacionEscaneoCedula {
  const PrevisualizacionEscaneoCedula({
    this.empleadoEncontrado,
    this.llegadaHoyExistente,
    this.cedulaDetectada,
    this.formatoCodigo,
    required this.textoOcr,
    this.sinCedulaDetectada = false,
  });

  final Empleado? empleadoEncontrado;
  final Llegada? llegadaHoyExistente;
  final String? cedulaDetectada;
  final String? formatoCodigo;
  final String textoOcr;
  final bool sinCedulaDetectada;
}

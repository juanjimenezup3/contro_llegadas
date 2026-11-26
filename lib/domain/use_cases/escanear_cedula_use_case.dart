import 'dart:typed_data';

import '../../core/utils/cedula_ocr_parser.dart';
import '../../core/utils/lector_cedula_parser.dart';
import '../entities/empleado.dart';
import '../entities/metodo_registro.dart';
import '../entities/previsualizacion_escaneo_cedula.dart';
import '../entities/resultado_escaneo_cedula.dart';
import '../entities/resultado_registro_llegada.dart';
import '../repositories/empleado_repository.dart';
import '../services/barcode_service.dart';
import '../services/ocr_service.dart';
import 'registrar_llegada_use_case.dart';

/// Caso de uso que procesa una captura en memoria (código de barras PDF417/QR o OCR)
/// y permite previsualizar antes de confirmar o registrar directamente la llegada.
class EscanearCedulaUseCase {
  const EscanearCedulaUseCase({
    required BarcodeService barcodeService,
    required OcrService ocrService,
    required EmpleadoRepository empleadoRepository,
    required RegistrarLlegadaUseCase registrarLlegadaUseCase,
  })  : _barcodeService = barcodeService,
        _ocrService = ocrService,
        _empleadoRepository = empleadoRepository,
        _registrarLlegadaUseCase = registrarLlegadaUseCase;

  final BarcodeService _barcodeService;
  final OcrService _ocrService;
  final EmpleadoRepository _empleadoRepository;
  final RegistrarLlegadaUseCase _registrarLlegadaUseCase;

  /// Detecta una cédula mediante PDF417/QR (o respaldo estricto de reverso OCR)
  /// sin registrar automáticamente en base de datos, para confirmación continua.
  Future<PrevisualizacionEscaneoCedula> detectarCodigoBarras(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    final codigo = await _barcodeService.decodificarImagen(
      imageBytes,
      brillo: brillo,
    );
    if (codigo != null) {
      final candidatos = LectorCedulaParser.extraerCandidatos(codigo.contenido);
      return _previsualizarCandidatos(
        candidatos: candidatos,
        textoOriginal: codigo.contenido,
        formatoCodigo: codigo.formato,
      );
    }

    final textoOcr = await _ocrService.reconocerTexto(
      imageBytes,
      brillo: brillo,
    );
    final candidatosOcr = CedulaOcrParser.extraerCandidatos(textoOcr);
    final coincidencia = await _buscarPrimerEmpleado(candidatosOcr);
    if (coincidencia != null) {
      final emp = coincidencia.empleado;
      final llegadaHoy = emp.id != null
          ? await _registrarLlegadaUseCase.obtenerLlegadaDeHoy(emp.id!)
          : null;
      return PrevisualizacionEscaneoCedula(
        empleadoEncontrado: emp,
        llegadaHoyExistente: llegadaHoy,
        cedulaDetectada: coincidencia.cedula,
        formatoCodigo: 'REVERSO_OCR',
        textoOcr: textoOcr,
      );
    }

    return PrevisualizacionEscaneoCedula(
      textoOcr: textoOcr,
      sinCedulaDetectada: true,
    );
  }

  /// Detecta una cédula mediante OCR de texto sin registrar automáticamente,
  /// permitiendo confirmar o corregir el número en pantalla.
  Future<PrevisualizacionEscaneoCedula> detectarTextoOcr(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    final textoOcr = await _ocrService.reconocerTexto(
      imageBytes,
      brillo: brillo,
    );
    final candidatos = CedulaOcrParser.extraerCandidatos(textoOcr);
    return _previsualizarCandidatos(
      candidatos: candidatos,
      textoOriginal: textoOcr,
      formatoCodigo: 'OCR',
    );
  }

  /// Decodifica el código de barras (PDF417/QR) de [imageBytes] y registra si coincide.
  ///
  /// Si el código PDF417/QR no alcanza a decodificarse (por ejemplo por baja
  /// resolución de cámara), intenta leer el reverso vía OCR estrictamente contra
  /// empleados ya registrados en SQLite para evitar falsas lecturas.
  Future<ResultadoEscaneoCedula> escanearCodigoBarras(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    final codigo = await _barcodeService.decodificarImagen(
      imageBytes,
      brillo: brillo,
    );
    if (codigo != null) {
      final candidatos = LectorCedulaParser.extraerCandidatos(codigo.contenido);
      return _resolverCandidatos(
        candidatos: candidatos,
        textoOriginal: codigo.contenido,
        formatoCodigo: codigo.formato,
      );
    }

    final textoOcr = await _ocrService.reconocerTexto(
      imageBytes,
      brillo: brillo,
    );
    final candidatosOcr = CedulaOcrParser.extraerCandidatos(textoOcr);
    final coincidencia = await _buscarPrimerEmpleado(candidatosOcr);
    if (coincidencia != null) {
      final resultadoRegistro =
          await _registrarLlegadaUseCase.registrarParaEmpleado(
        coincidencia.empleado,
        MetodoRegistro.escaner,
      );
      return ResultadoEscaneoCedula(
        resultadoRegistro: resultadoRegistro,
        cedulaDetectada: coincidencia.cedula,
        formatoCodigo: 'REVERSO_OCR',
        textoOcr: textoOcr,
      );
    }

    return ResultadoEscaneoCedula(
      textoOcr: textoOcr,
      sinCedulaDetectada: true,
    );
  }

  /// Extrae posibles cédulas desde [imageBytes] usando OCR de texto y registra si coincide.
  Future<ResultadoEscaneoCedula> escanearBytes(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    final textoOcr = await _ocrService.reconocerTexto(
      imageBytes,
      brillo: brillo,
    );
    final candidatos = CedulaOcrParser.extraerCandidatos(textoOcr);
    return _resolverCandidatos(
      candidatos: candidatos,
      textoOriginal: textoOcr,
    );
  }

  Future<({String cedula, Empleado empleado})?> _buscarPrimerEmpleado(
    List<String> candidatos,
  ) async {
    for (final cedula in candidatos) {
      final empleado = await _empleadoRepository.buscarPorCedula(cedula);
      if (empleado != null) {
        return (cedula: cedula, empleado: empleado);
      }
    }
    return null;
  }

  Future<PrevisualizacionEscaneoCedula> _previsualizarCandidatos({
    required List<String> candidatos,
    required String textoOriginal,
    String? formatoCodigo,
  }) async {
    if (candidatos.isEmpty) {
      return PrevisualizacionEscaneoCedula(
        textoOcr: textoOriginal,
        formatoCodigo: formatoCodigo,
        sinCedulaDetectada: true,
      );
    }

    final coincidencia = await _buscarPrimerEmpleado(candidatos);
    if (coincidencia != null) {
      final emp = coincidencia.empleado;
      final llegadaHoy = emp.id != null
          ? await _registrarLlegadaUseCase.obtenerLlegadaDeHoy(emp.id!)
          : null;
      return PrevisualizacionEscaneoCedula(
        empleadoEncontrado: emp,
        llegadaHoyExistente: llegadaHoy,
        cedulaDetectada: coincidencia.cedula,
        formatoCodigo: formatoCodigo,
        textoOcr: textoOriginal,
      );
    }

    return PrevisualizacionEscaneoCedula(
      cedulaDetectada: candidatos.first,
      formatoCodigo: formatoCodigo,
      textoOcr: textoOriginal,
    );
  }

  Future<ResultadoEscaneoCedula> _resolverCandidatos({
    required List<String> candidatos,
    required String textoOriginal,
    String? formatoCodigo,
  }) async {
    if (candidatos.isEmpty) {
      return ResultadoEscaneoCedula(
        textoOcr: textoOriginal,
        formatoCodigo: formatoCodigo,
        sinCedulaDetectada: true,
      );
    }

    final coincidencia = await _buscarPrimerEmpleado(candidatos);
    if (coincidencia != null) {
      final resultadoRegistro =
          await _registrarLlegadaUseCase.registrarParaEmpleado(
        coincidencia.empleado,
        MetodoRegistro.escaner,
      );
      return ResultadoEscaneoCedula(
        resultadoRegistro: resultadoRegistro,
        cedulaDetectada: coincidencia.cedula,
        formatoCodigo: formatoCodigo,
        textoOcr: textoOriginal,
      );
    }

    final primeraCedula = candidatos.first;
    return ResultadoEscaneoCedula(
      resultadoRegistro: EmpleadoNoEncontrado(criterio: primeraCedula),
      cedulaDetectada: primeraCedula,
      formatoCodigo: formatoCodigo,
      textoOcr: textoOriginal,
    );
  }
}

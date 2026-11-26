import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/date_time_formatter.dart';
import '../../domain/entities/empleado.dart';
import '../../domain/entities/llegada.dart';
import '../../domain/entities/metodo_registro.dart';
import '../../domain/entities/previsualizacion_escaneo_cedula.dart';
import '../../domain/entities/resultado_registro_llegada.dart';
import '../../domain/services/camera_config_service.dart';
import '../../domain/use_cases/escanear_cedula_use_case.dart';
import '../../domain/use_cases/registrar_llegada_use_case.dart';

/// Modo de lectura dentro del panel continuo de cámara.
enum _ModoEscaneoCamara {
  codigoBarras,
  textoOcr,
}

/// Panel embebido de cámara continua con configuración de luz, espejo, zoom,
/// confirmación en sitio y corrección directa sin salir de la pantalla.
class PanelEscanerCamara extends StatefulWidget {
  const PanelEscanerCamara({
    super.key,
    required this.escanearCedulaUseCase,
    required this.registrarLlegadaUseCase,
    required this.onConfirmarEmpleado,
    this.onYaRegistrado,
    this.cameraConfigService,
    this.compacto = false,
    this.autoIniciarCamara = true,
    this.deteccionInicial,
  });

  final EscanearCedulaUseCase escanearCedulaUseCase;
  final RegistrarLlegadaUseCase registrarLlegadaUseCase;
  final Future<ResultadoRegistroLlegada> Function(
    Empleado empleado,
    MetodoRegistro metodo,
  ) onConfirmarEmpleado;
  final void Function(Empleado empleado, Llegada llegadaExistente)?
      onYaRegistrado;
  final CameraConfigService? cameraConfigService;
  final bool compacto;
  final bool autoIniciarCamara;
  final PrevisualizacionEscaneoCedula? deteccionInicial;

  @override
  State<PanelEscanerCamara> createState() => _PanelEscanerCamaraState();
}

class _PanelEscanerCamaraState extends State<PanelEscanerCamara> {
  final TextEditingController _correccionController = TextEditingController();
  final FocusNode _correccionFocusNode = FocusNode();
  final FocusNode _confirmFocusNode = FocusNode();

  List<CameraDescription> _cameras = const [];
  CameraController? _controller;
  int _selectedCameraIndex = 0;

  bool _inicializando = true;
  bool _capturaEnCurso = false;
  bool _escaneoManualPendiente = false;
  bool _confirmando = false;

  _ModoEscaneoCamara _modo = _ModoEscaneoCamara.codigoBarras;
  bool _autoEscaneo = true;
  bool _marcoVertical = false;
  double _previewZoom = 1.0;
  bool _modoEspejo = false;

  bool _mostrarConfiguracion = false;
  bool _guardandoConfig = false;
  String? _camaraNombreGuardada;

  bool _mostrarControlesLuz = false;
  bool _luzPantalla = false;
  bool _linternaActiva = false;
  double _nivelLuz = 0.0;
  double _minExposureOffset = 0.0;
  double _maxExposureOffset = 0.0;

  Timer? _autoTimer;
  Timer? _focusRingTimer;
  Timer? _confirmToastTimer;
  Timer? _avisoYaRegistradoTimer;
  Offset? _focusRingNormalized;

  String? _errorCamara;
  String? _mensajeManual;
  String? _mensajeConfirmado;
  String? _avisoYaRegistrado;
  String? _resolucionCamara;

  PrevisualizacionEscaneoCedula? _deteccionPendiente;
  bool _editandoCorreccion = false;
  List<Empleado> _sugerenciasCorreccion = const [];
  int _sugerenciasRequestId = 0;

  String? _ultimaCedulaCooldown;
  DateTime? _ultimoCooldownAt;

  @override
  void initState() {
    super.initState();
    final inicial = widget.deteccionInicial;
    final inicialYaRegistrado = inicial != null &&
        inicial.empleadoEncontrado != null &&
        inicial.llegadaHoyExistente != null;
    if (inicialYaRegistrado) {
      _mostrarAvisoYaRegistrado(
        inicial.empleadoEncontrado!,
        inicial.llegadaHoyExistente!,
        desdeInitState: true,
      );
    } else if (inicial != null) {
      _deteccionPendiente = inicial;
      _editandoCorreccion = inicial.empleadoEncontrado == null;
      _correccionController.text =
          inicial.cedulaDetectada ?? inicial.empleadoEncontrado?.cedula ?? '';
    }

    if (widget.autoIniciarCamara) {
      _iniciarConConfiguracion();
    } else {
      _inicializando = false;
      _cargarConfiguracionGuardada();
    }

    if (!inicialYaRegistrado &&
        inicial != null &&
        _correccionController.text.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _actualizarSugerenciasCorreccion(_correccionController.text);
        }
      });
    }
    if (!inicialYaRegistrado && inicial != null && !_editandoCorreccion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _confirmFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _focusRingTimer?.cancel();
    _confirmToastTimer?.cancel();
    _avisoYaRegistradoTimer?.cancel();
    _correccionController.dispose();
    _correccionFocusNode.dispose();
    _confirmFocusNode.dispose();
    _controller?.dispose();
    super.dispose();
  }

  String _nombreCamaraLimpio(String rawName) {
    final idx = rawName.indexOf('<');
    final limpio = idx > 0 ? rawName.substring(0, idx) : rawName;
    return limpio.trim();
  }

  Future<void> _cargarConfiguracionGuardada() async {
    final service = widget.cameraConfigService;
    if (service == null) return;
    try {
      final config = await service.cargar();
      if (!mounted) return;
      setState(() {
        _camaraNombreGuardada = config.camaraNombre;
        _modo = config.modoCodigoBarras
            ? _ModoEscaneoCamara.codigoBarras
            : _ModoEscaneoCamara.textoOcr;
        _marcoVertical = config.marcoVertical;
        _previewZoom = config.previewZoom;
        _modoEspejo = config.modoEspejo;
        _autoEscaneo = config.autoEscaneo;
        _luzPantalla = config.luzPantalla;
        _nivelLuz = config.nivelLuz;
      });
    } catch (_) {}
  }

  Future<void> _iniciarConConfiguracion() async {
    await _cargarConfiguracionGuardada();
    if (!mounted) return;
    await _inicializarCamaras();
  }

  Future<void> _guardarConfiguracion() async {
    final service = widget.cameraConfigService;
    if (service == null || _guardandoConfig) return;
    setState(() => _guardandoConfig = true);
    try {
      final camaraActual = (_cameras.isNotEmpty &&
              _selectedCameraIndex >= 0 &&
              _selectedCameraIndex < _cameras.length)
          ? _nombreCamaraLimpio(_cameras[_selectedCameraIndex].name)
          : _camaraNombreGuardada;
      final actual = await service.cargar();
      await service.guardar(
        actual.copyWith(
          camaraNombre: camaraActual,
          clearCamaraNombre: camaraActual == null,
          modoCodigoBarras: _modo == _ModoEscaneoCamara.codigoBarras,
          marcoVertical: _marcoVertical,
          previewZoom: _previewZoom,
          modoEspejo: _modoEspejo,
          autoEscaneo: _autoEscaneo,
          luzPantalla: _luzPantalla,
          nivelLuz: _nivelLuz,
        ),
      );
      if (!mounted) return;
      _confirmToastTimer?.cancel();
      setState(() {
        _camaraNombreGuardada = camaraActual;
        _guardandoConfig = false;
        _mensajeManual = null;
        _mensajeConfirmado = '✓ Configuración de cámara guardada';
      });
      _confirmToastTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => _mensajeConfirmado = null);
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardandoConfig = false;
        _mensajeManual = 'No se pudo guardar la configuración: $error';
      });
    }
  }

  Future<void> _inicializarCamaras() async {
    if (!mounted) return;
    setState(() {
      _inicializando = true;
      _errorCamara = null;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _cameras = const [];
          _inicializando = false;
          _errorCamara =
              'No se detectó ninguna cámara conectada en este computador.';
        });
        return;
      }

      _cameras = cameras;
      var initialIndex = 0;
      if (_camaraNombreGuardada != null) {
        final matchIdx = cameras.indexWhere(
          (c) => _nombreCamaraLimpio(c.name) == _camaraNombreGuardada,
        );
        if (matchIdx >= 0) {
          initialIndex = matchIdx;
        }
      }
      await _abrirCamara(initialIndex);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _inicializando = false;
        _errorCamara = 'No fue posible acceder a la cámara: $error';
      });
    }
  }

  Future<void> _abrirCamara(int index) async {
    final previous = _controller;
    _controller = null;
    if (previous != null) {
      try {
        await previous.dispose();
      } catch (_) {}
    }

    CameraController? initializedController;
    Object? lastError;

    for (final preset in [ResolutionPreset.veryHigh, ResolutionPreset.high]) {
      final candidate = CameraController(
        _cameras[index],
        preset,
        enableAudio: false,
      );
      try {
        await candidate.initialize();
        initializedController = candidate;
        break;
      } catch (error) {
        lastError = error;
        try {
          await candidate.dispose();
        } catch (_) {}
      }
    }

    if (initializedController == null) {
      if (!mounted) return;
      setState(() {
        _inicializando = false;
        _errorCamara = 'Error iniciando la cámara seleccionada: $lastError';
      });
      return;
    }

    final activeController = initializedController;
    await _activarAutoenfoqueSeguro(activeController);

    var minExp = 0.0;
    var maxExp = 0.0;
    try {
      minExp = await activeController.getMinExposureOffset();
      maxExp = await activeController.getMaxExposureOffset();
    } catch (_) {}

    if (!mounted) {
      try {
        await activeController.dispose();
      } catch (_) {}
      return;
    }

    final previewSize = activeController.value.previewSize;
    final resTexto = previewSize != null
        ? '${previewSize.width.round()}×${previewSize.height.round()}'
        : null;

    setState(() {
      _selectedCameraIndex = index;
      _controller = activeController;
      _resolucionCamara = resTexto;
      _minExposureOffset = minExp;
      _maxExposureOffset = maxExp;
      _linternaActiva = false;
      _marcoVertical = activeController.value.aspectRatio < 1.0 &&
          _modo == _ModoEscaneoCamara.textoOcr;
      _inicializando = false;
      _errorCamara = null;
      _mensajeManual = null;
    });

    await _aplicarExposicionHardware(_nivelLuz);
    _programarTimerSiAplica();
  }

  Future<void> _activarAutoenfoqueSeguro(CameraController controller) async {
    try {
      await controller.setFocusMode(FocusMode.auto);
    } catch (_) {}
    try {
      await controller.setExposureMode(ExposureMode.auto);
    } catch (_) {}
  }

  Future<void> _aplicarExposicionHardware(double nivelLuz) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    if (_maxExposureOffset <= _minExposureOffset) {
      return;
    }
    try {
      final offset = nivelLuz >= 0
          ? nivelLuz * _maxExposureOffset
          : (nivelLuz / -0.3) * _minExposureOffset;
      await controller.setExposureOffset(
        offset.clamp(_minExposureOffset, _maxExposureOffset),
      );
    } catch (_) {}
  }

  Future<void> _toggleLinterna(bool activar) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }
    try {
      await controller.setFlashMode(activar ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() {
        _linternaActiva = activar;
        _mensajeManual = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _linternaActiva = false;
        _mensajeManual =
            'Esta cámara no tiene flash físico; usa Brillo o Luz pantalla.';
      });
    }
  }

  Future<void> _enfocarEnPunto(Offset normalizedPoint) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final clamped = Offset(
      normalizedPoint.dx.clamp(0.0, 1.0),
      normalizedPoint.dy.clamp(0.0, 1.0),
    );

    _focusRingTimer?.cancel();
    setState(() => _focusRingNormalized = clamped);
    _focusRingTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _focusRingNormalized = null);
      }
    });

    try {
      await controller.setFocusPoint(clamped);
    } catch (_) {}
    try {
      await controller.setExposurePoint(clamped);
    } catch (_) {}
    try {
      await controller.setFocusMode(FocusMode.auto);
    } catch (_) {}
  }

  void _cambiarModo(_ModoEscaneoCamara nuevoModo) {
    setState(() {
      _modo = nuevoModo;
      _autoEscaneo = nuevoModo == _ModoEscaneoCamara.codigoBarras;
      _mensajeManual = null;
    });
    _programarTimerSiAplica();
  }

  void _toggleAutoEscaneo(bool enabled) {
    setState(() {
      _autoEscaneo = enabled;
      _mensajeManual = null;
    });
    _programarTimerSiAplica();
  }

  void _programarTimerSiAplica() {
    _autoTimer?.cancel();
    if (!_autoEscaneo ||
        _controller == null ||
        _errorCamara != null ||
        _deteccionPendiente != null) {
      return;
    }

    final intervalMs = _modo == _ModoEscaneoCamara.codigoBarras ? 700 : 1800;
    _autoTimer = Timer.periodic(
      Duration(milliseconds: intervalMs),
      (_) {
        if (!_capturaEnCurso &&
            _deteccionPendiente == null &&
            _controller != null &&
            mounted) {
          _capturarYEscanear(desdeAutoTimer: true);
        }
      },
    );
  }

  bool _enCooldown(String cedula) {
    final at = _ultimoCooldownAt;
    if (at == null || _ultimaCedulaCooldown != cedula) {
      return false;
    }
    return DateTime.now().difference(at) < const Duration(seconds: 4);
  }

  void _registrarCooldown(String? cedula) {
    if (cedula == null || cedula.isEmpty) return;
    _ultimaCedulaCooldown = cedula;
    _ultimoCooldownAt = DateTime.now();
  }

  void _mostrarAvisoYaRegistrado(
    Empleado empleado,
    Llegada llegadaHoy, {
    bool desdeInitState = false,
  }) {
    _registrarCooldown(empleado.cedula);
    final texto =
        '⚠️ ${empleado.nombre} ya registró hoy a las ${DateTimeFormatter.formatTime12h(llegadaHoy.hora)}';

    _avisoYaRegistradoTimer?.cancel();
    if (desdeInitState) {
      _avisoYaRegistrado = texto;
    } else if (mounted) {
      setState(() {
        _avisoYaRegistrado = texto;
        _mensajeManual = null;
      });
    }

    _avisoYaRegistradoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() => _avisoYaRegistrado = null);
      }
    });

    if (desdeInitState) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onYaRegistrado?.call(empleado, llegadaHoy);
        }
      });
    } else {
      widget.onYaRegistrado?.call(empleado, llegadaHoy);
    }
  }

  Future<void> _capturarYEscanear({bool desdeAutoTimer = false}) async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _deteccionPendiente != null) {
      return;
    }

    if (_capturaEnCurso) {
      if (!desdeAutoTimer) {
        _escaneoManualPendiente = true;
      }
      return;
    }

    _capturaEnCurso = true;
    if (!desdeAutoTimer && _mensajeManual != null && mounted) {
      setState(() => _mensajeManual = null);
    }

    try {
      final xFile = await controller.takePicture();
      final Uint8List bytes;
      try {
        bytes = await xFile.readAsBytes();
      } finally {
        final tempFile = File(xFile.path);
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      }

      final PrevisualizacionEscaneoCedula deteccion =
          _modo == _ModoEscaneoCamara.codigoBarras
              ? await widget.escanearCedulaUseCase.detectarCodigoBarras(
                  bytes,
                  brillo: _nivelLuz,
                )
              : await widget.escanearCedulaUseCase.detectarTextoOcr(
                  bytes,
                  brillo: _nivelLuz,
                );

      if (!mounted) return;

      if (deteccion.sinCedulaDetectada) {
        if (!desdeAutoTimer) {
          setState(() {
            _mensajeManual = _modo == _ModoEscaneoCamara.codigoBarras
                ? 'No se detectó PDF417/QR claro. Ajusta la luz, distancia o cambia a OCR.'
                : 'No se detectó número legible. Mejora luz/enfoque o edítalo manualmente.';
          });
        }
        return;
      }

      final cedula =
          deteccion.cedulaDetectada ?? deteccion.empleadoEncontrado?.cedula;
      if (desdeAutoTimer && cedula != null && _enCooldown(cedula)) {
        return;
      }

      if (deteccion.empleadoEncontrado != null &&
          deteccion.llegadaHoyExistente != null) {
        _mostrarAvisoYaRegistrado(
          deteccion.empleadoEncontrado!,
          deteccion.llegadaHoyExistente!,
        );
        return;
      }

      _autoTimer?.cancel();
      final iniciarCorreccion = deteccion.empleadoEncontrado == null;
      _correccionController.text = cedula ?? '';
      setState(() {
        _deteccionPendiente = deteccion;
        _editandoCorreccion = iniciarCorreccion;
        _sugerenciasCorreccion = const [];
        _mensajeManual = null;
      });

      if (iniciarCorreccion && _correccionController.text.isNotEmpty) {
        await _actualizarSugerenciasCorreccion(_correccionController.text);
      }
      if (iniciarCorreccion && mounted) {
        _correccionFocusNode.requestFocus();
      } else if (!iniciarCorreccion && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _confirmFocusNode.requestFocus();
          }
        });
      }
    } catch (error) {
      if (!mounted || desdeAutoTimer) return;
      setState(() {
        _mensajeManual = 'Error al capturar con la cámara: $error';
      });
    } finally {
      _capturaEnCurso = false;
      if (_escaneoManualPendiente &&
          mounted &&
          _deteccionPendiente == null &&
          _controller != null) {
        _escaneoManualPendiente = false;
        unawaited(_capturarYEscanear(desdeAutoTimer: false));
      } else {
        _escaneoManualPendiente = false;
      }
    }
  }

  Future<void> _actualizarSugerenciasCorreccion(String query) async {
    final requestId = ++_sugerenciasRequestId;
    final lista = await widget.registrarLlegadaUseCase.buscarSugerencias(
      query,
      limite: 4,
    );
    if (!mounted || requestId != _sugerenciasRequestId) return;
    setState(() => _sugerenciasCorreccion = lista);
  }

  Future<void> _confirmarEmpleado(Empleado empleado) async {
    if (_confirmando) return;
    setState(() => _confirmando = true);

    try {
      final resultado = await widget.onConfirmarEmpleado(
        empleado,
        MetodoRegistro.escaner,
      );
      if (!mounted) return;

      _registrarCooldown(empleado.cedula);
      _correccionController.clear();

      String? avisoVerde;
      String? avisoManual;
      if (resultado is RegistroExitoso) {
        avisoVerde =
            '✓ Confirmada: ${empleado.nombre} (${DateTimeFormatter.formatTime12h(resultado.llegada.hora)})';
      } else if (resultado is RegistroDuplicado) {
        avisoManual =
            '${empleado.nombre} ya registró hoy a las ${DateTimeFormatter.formatTime12h(resultado.llegadaExistente.hora)}.';
      } else if (resultado is EmpleadoInactivo) {
        avisoManual = '${empleado.nombre} está INACTIVO.';
      }

      setState(() {
        _deteccionPendiente = null;
        _editandoCorreccion = false;
        _sugerenciasCorreccion = const [];
        _confirmando = false;
        _mensajeConfirmado = avisoVerde;
        _mensajeManual = avisoManual;
      });

      if (avisoVerde != null) {
        _confirmToastTimer?.cancel();
        _confirmToastTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) {
            setState(() => _mensajeConfirmado = null);
          }
        });
      }

      _programarTimerSiAplica();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _confirmando = false;
        _mensajeManual = 'No se pudo registrar la confirmación: $error';
      });
    }
  }

  void _descartarDeteccion() {
    final actual = _deteccionPendiente;
    _registrarCooldown(
      actual?.cedulaDetectada ?? actual?.empleadoEncontrado?.cedula,
    );
    _correccionController.clear();
    setState(() {
      _deteccionPendiente = null;
      _editandoCorreccion = false;
      _sugerenciasCorreccion = const [];
      _mensajeManual = null;
    });
    _programarTimerSiAplica();
  }

  void _activarModoCorreccion() {
    final actual = _deteccionPendiente;
    final textoInicial =
        actual?.cedulaDetectada ?? actual?.empleadoEncontrado?.cedula ?? '';
    _correccionController.text = textoInicial;
    setState(() {
      _editandoCorreccion = true;
    });
    _actualizarSugerenciasCorreccion(textoInicial);
    _correccionFocusNode.requestFocus();
  }

  Future<void> _enviarCorreccionPorEnter() async {
    final activos = _sugerenciasCorreccion
        .where((e) => e.estado == EstadoEmpleado.activo)
        .toList();
    if (activos.length == 1) {
      await _confirmarEmpleado(activos.first);
      return;
    }

    final limpio = _correccionController.text.replaceAll(RegExp(r'[.\s]'), '');
    if (limpio.isEmpty) return;
    final exactos = activos.where((e) => e.cedula == limpio).toList();
    if (exactos.length == 1) {
      await _confirmarEmpleado(exactos.first);
    }
  }

  List<double> _buildBrightnessColorMatrix(double boost) {
    final scale = boost >= 0 ? (1.0 + boost * 0.45) : (1.0 + boost * 0.8);
    final bias = boost >= 0 ? (boost * 55.0) : (boost * 20.0);
    return <double>[
      scale, 0, 0, 0, bias,
      0, scale, 0, 0, bias,
      0, 0, scale, 0, bias,
      0, 0, 0, 1, 0,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final luzActiva =
        _luzPantalla || _linternaActiva || _nivelLuz.abs() > 0.01;
    final padding = widget.compacto
        ? const EdgeInsets.all(10)
        : const EdgeInsets.all(14);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context),
            if (_mostrarConfiguracion) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: widget.compacto ? 120 : 185,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildControlsWrap(luzActiva),
                      if (_mostrarControlesLuz) ...[
                        const SizedBox(height: 8),
                        _buildLightConfigBar(),
                      ],
                    ],
                  ),
                ),
              ),
              if (widget.cameraConfigService != null) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                    key: const Key('camera_save_config_button'),
                    onPressed:
                        _guardandoConfig ? null : _guardarConfiguracion,
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: Text(
                      _guardandoConfig
                          ? 'Guardando...'
                          : 'Guardar configuración',
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: _luzPantalla ? Colors.white : const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(12),
                  border: _luzPantalla
                      ? Border.all(color: const Color(0xFFE2E8F0), width: 1.5)
                      : null,
                ),
                padding: _luzPantalla
                    ? EdgeInsets.all(widget.compacto ? 14 : 22)
                    : EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    color: const Color(0xFF0F172A),
                    child: _buildPreviewStack(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _buildBottomActionRow(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.qr_code_scanner, size: 20, color: Color(0xFF1E3A5F)),
        const SizedBox(width: 8),
        Text(
          'Cámara continua',
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        if (_resolucionCamara != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _resolucionCamara!,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ],
        const SizedBox(width: 10),
        if (_cameras.length > 1)
          Expanded(
            child: DropdownButtonFormField<int>(
              initialValue: _selectedCameraIndex,
              isExpanded: true,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              ),
              items: [
                for (var i = 0; i < _cameras.length; i++)
                  DropdownMenuItem(
                    value: i,
                    child: Text(
                      _nombreCamaraLimpio(_cameras[i].name),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null && value != _selectedCameraIndex) {
                  _abrirCamara(value);
                }
              },
            ),
          )
        else if (_cameras.isNotEmpty)
          Expanded(
            child: Text(
              _nombreCamaraLimpio(_cameras.first.name),
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          )
        else
          const Spacer(),
        const SizedBox(width: 6),
        OutlinedButton.icon(
          key: const Key('camera_settings_toggle'),
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
          onPressed: () {
            setState(() => _mostrarConfiguracion = !_mostrarConfiguracion);
          },
          icon: Icon(
            _mostrarConfiguracion
                ? Icons.keyboard_arrow_up
                : Icons.keyboard_arrow_down,
            size: 18,
          ),
          label: const Text('Ajustes'),
        ),
      ],
    );
  }

  Widget _buildControlsWrap(bool luzActiva) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<_ModoEscaneoCamara>(
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment<_ModoEscaneoCamara>(
              value: _ModoEscaneoCamara.codigoBarras,
              icon: Icon(Icons.qr_code_2, size: 14),
              label: Text('Código'),
            ),
            ButtonSegment<_ModoEscaneoCamara>(
              value: _ModoEscaneoCamara.textoOcr,
              icon: Icon(Icons.text_fields, size: 14),
              label: Text('OCR'),
            ),
          ],
          selected: {_modo},
          onSelectionChanged: (s) => _cambiarModo(s.first),
        ),
        SegmentedButton<bool>(
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment<bool>(
              value: false,
              icon: Icon(Icons.crop_landscape, size: 14),
              label: Text('Horiz.'),
            ),
            ButtonSegment<bool>(
              value: true,
              icon: Icon(Icons.crop_portrait, size: 14),
              label: Text('Vert.'),
            ),
          ],
          selected: {_marcoVertical},
          onSelectionChanged: (s) => setState(() => _marcoVertical = s.first),
        ),
        SegmentedButton<double>(
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment<double>(value: 1.0, label: Text('1x')),
            ButtonSegment<double>(value: 1.6, label: Text('1.6x')),
            ButtonSegment<double>(value: 2.2, label: Text('2.2x')),
          ],
          selected: {_previewZoom},
          onSelectionChanged: (s) => setState(() => _previewZoom = s.first),
        ),
        FilterChip(
          avatar: const Icon(Icons.flip, size: 14),
          label: const Text('Espejo'),
          selected: _modoEspejo,
          onSelected: (v) => setState(() => _modoEspejo = v),
          visualDensity: VisualDensity.compact,
        ),
        FilterChip(
          key: const Key('camera_light_toggle_chip'),
          avatar: Icon(
            Icons.wb_sunny_outlined,
            size: 14,
            color: luzActiva ? const Color(0xFFB45309) : null,
          ),
          label: Text(luzActiva ? 'Luz ON' : 'Luz'),
          selected: _mostrarControlesLuz || luzActiva,
          onSelected: (v) => setState(() => _mostrarControlesLuz = v),
          visualDensity: VisualDensity.compact,
        ),
        FilterChip(
          label: const Text('Auto'),
          selected: _autoEscaneo,
          onSelected: _toggleAutoEscaneo,
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _buildLightConfigBar() {
    final pct = (_nivelLuz * 100).round();
    final pctLabel = pct > 0 ? '+$pct%' : '$pct%';

    return Container(
      key: const Key('camera_light_bar'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFCE8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Wrap(
        spacing: 10,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          FilterChip(
            key: const Key('camera_screen_light_chip'),
            avatar: const Icon(Icons.light_mode, size: 14),
            label: const Text('Luz pantalla'),
            selected: _luzPantalla,
            onSelected: (v) => setState(() => _luzPantalla = v),
            visualDensity: VisualDensity.compact,
          ),
          if (_controller != null && _errorCamara == null)
            FilterChip(
              key: const Key('camera_torch_chip'),
              avatar: const Icon(Icons.flashlight_on_outlined, size: 14),
              label: const Text('Linterna'),
              selected: _linternaActiva,
              onSelected: _toggleLinterna,
              visualDensity: VisualDensity.compact,
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.brightness_6, size: 16, color: Color(0xFF92400E)),
              const SizedBox(width: 4),
              Text(
                'Brillo ($pctLabel)',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF78350F),
                ),
              ),
              SizedBox(
                width: widget.compacto ? 130 : 170,
                child: Slider(
                  key: const Key('camera_brightness_slider'),
                  value: _nivelLuz,
                  min: -0.30,
                  max: 1.00,
                  divisions: 26,
                  onChanged: (value) {
                    setState(() => _nivelLuz = value);
                    _aplicarExposicionHardware(value);
                  },
                ),
              ),
              if (_nivelLuz.abs() > 0.01)
                IconButton(
                  tooltip: 'Restablecer brillo',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() => _nivelLuz = 0.0);
                    _aplicarExposicionHardware(0.0);
                  },
                  icon: const Icon(Icons.restart_alt, size: 17),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewStack() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            _buildCameraFeed(constraints),
            if (_avisoYaRegistrado != null && _deteccionPendiente == null)
              Align(
                alignment: Alignment.topCenter,
                child: Container(
                  key: const Key('camera_already_registered_banner'),
                  margin: const EdgeInsets.all(8),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFF59E0B),
                      width: 1.5,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x330F172A),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFFB45309),
                        size: 19,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _avisoYaRegistrado!,
                          style: const TextStyle(
                            color: Color(0xFF92400E),
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Cerrar aviso',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                        onPressed: () {
                          _avisoYaRegistradoTimer?.cancel();
                          setState(() => _avisoYaRegistrado = null);
                        },
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_deteccionPendiente != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.94,
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(8),
                    child: _buildConfirmationCard(_deteccionPendiente!),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCameraFeed(BoxConstraints constraints) {
    if (_inicializando) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_errorCamara != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off_outlined,
                  color: Colors.white70, size: 32),
              const SizedBox(height: 6),
              Text(
                _errorCamara!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _inicializarCamaras,
                icon: const Icon(Icons.refresh, size: 17),
                label: const Text('Reintentar cámara'),
              ),
            ],
          ),
        ),
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.videocam_outlined, color: Colors.white54, size: 34),
              SizedBox(height: 6),
              Text(
                'Cámara en espera',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
            ],
          ),
        ),
      );
    }

    final previewAspect = controller.value.aspectRatio.clamp(0.55, 1.85);
    Widget preview = Transform.flip(
      flipX: _modoEspejo,
      child: CameraPreview(controller),
    );
    if (_nivelLuz.abs() > 0.01) {
      preview = ColorFiltered(
        colorFilter: ColorFilter.matrix(_buildBrightnessColorMatrix(_nivelLuz)),
        child: preview,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        if (width <= 0 || height <= 0) return;
        final rawX = (details.localPosition.dx / width).clamp(0.0, 1.0);
        final x = _modoEspejo ? 1.0 - rawX : rawX;
        final y = (details.localPosition.dy / height).clamp(0.0, 1.0);
        _enfocarEnPunto(Offset(x, y));
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Transform.scale(
            scale: _previewZoom,
            child: Center(
              child: AspectRatio(
                aspectRatio: previewAspect,
                child: preview,
              ),
            ),
          ),
          Center(
            child: FractionallySizedBox(
              widthFactor: _marcoVertical
                  ? (controller.value.aspectRatio < 1.0 ? 0.78 : 0.34)
                  : (controller.value.aspectRatio < 1.0 ? 0.86 : 0.72),
              heightFactor: _marcoVertical
                  ? (controller.value.aspectRatio < 1.0 ? 0.72 : 0.84)
                  : (_modo == _ModoEscaneoCamara.codigoBarras
                      ? (controller.value.aspectRatio < 1.0 ? 0.34 : 0.48)
                      : (controller.value.aspectRatio < 1.0 ? 0.42 : 0.64)),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: _deteccionPendiente != null
                        ? const Color(0xFF22C55E)
                        : const Color(0xFF38BDF8),
                    width: 2.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          if (_focusRingNormalized != null)
            Positioned(
              left: ((_modoEspejo
                          ? 1.0 - _focusRingNormalized!.dx
                          : _focusRingNormalized!.dx) *
                      constraints.maxWidth) -
                  24,
              top: (_focusRingNormalized!.dy * constraints.maxHeight) - 24,
              child: IgnorePointer(
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFFACC15),
                      width: 2.5,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildConfirmationCard(PrevisualizacionEscaneoCedula deteccion) {
    final empleado = deteccion.empleadoEncontrado;
    final enCorreccion = _editandoCorreccion || empleado == null;

    if (!enCorreccion) {
      final llegadaHoy = deteccion.llegadaHoyExistente;
      final activo = empleado.estado == EstadoEmpleado.activo;
      final puedeConfirmar = activo && llegadaHoy == null && !_confirmando;

      return Focus(
        focusNode: _confirmFocusNode,
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.numpadEnter) {
            if (puedeConfirmar) {
              _confirmarEmpleado(empleado);
              return KeyEventResult.handled;
            }
            if (llegadaHoy != null && !_confirmando) {
              _descartarDeteccion();
              return KeyEventResult.handled;
            }
          } else if (event.logicalKey == LogicalKeyboardKey.escape) {
            if (!_confirmando) {
              _descartarDeteccion();
              return KeyEventResult.handled;
            }
          }
          return KeyEventResult.ignored;
        },
        child: Container(
          key: const Key('camera_confirmation_card'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF16A34A), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x400F172A),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  color: Color(0xFF15803D),
                  size: 20,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '¿Confirmar llegada?',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                if (deteccion.formatoCodigo != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      deteccion.formatoCodigo!,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF166534),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              empleado.nombre,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: Color(0xFF0F172A),
              ),
            ),
            Text(
              'Cédula: ${empleado.cedula}'
              '${empleado.puestoTrabajo != null ? ' • ${empleado.puestoTrabajo}' : ''}',
              style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            if (llegadaHoy != null) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '⚠️ Ya registró llegada hoy a las ${DateTimeFormatter.formatTime12h(llegadaHoy.hora)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ] else if (!activo) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Empleado INACTIVO en la base de datos.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF991B1B),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  key: const Key('camera_confirm_discard_button'),
                  onPressed: _confirmando ? null : _descartarDeteccion,
                  child: const Text('Descartar'),
                ),
                OutlinedButton.icon(
                  key: const Key('camera_confirm_edit_button'),
                  onPressed: _confirmando ? null : _activarModoCorreccion,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Corregir'),
                ),
                FilledButton.icon(
                  key: const Key('camera_confirm_yes_button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF15803D),
                  ),
                  onPressed: puedeConfirmar
                      ? () => _confirmarEmpleado(empleado)
                      : null,
                  icon: const Icon(Icons.check, size: 17),
                  label: const Text('Confirmar (Sí / Enter)'),
                ),
              ],
            ),
          ],
        ),
        ),
      );
    }

    final noEncontradoTexto = empleado == null
        ? 'No encontrada (${deteccion.cedulaDetectada ?? "?"}) — corrige aquí'
        : 'Corregir cédula detectada';

    return Container(
      key: const Key('camera_confirmation_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD97706), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x400F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note,
                color: Color(0xFFB45309),
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  noEncontradoTexto,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              TextButton(
                key: const Key('camera_correction_cancel_button'),
                onPressed: _confirmando ? null : _descartarDeteccion,
                child: const Text('Cancelar'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('camera_correction_input'),
            controller: _correccionController,
            focusNode: _correccionFocusNode,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onChanged: _actualizarSugerenciasCorreccion,
            onSubmitted: (_) => _enviarCorreccionPorEnter(),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
              hintText: 'Corrige la cédula o últimos 4 dígitos...',
              prefixIcon: Icon(Icons.badge_outlined, size: 18),
            ),
          ),
          if (_sugerenciasCorreccion.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final emp in _sugerenciasCorreccion)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            emp.nombre,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          Text(
                            'Cédula: ${emp.cedula}'
                            '${emp.estado == EstadoEmpleado.inactivo ? ' • INACTIVO' : ''}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      key: Key('camera_correction_confirm_${emp.cedula}'),
                      onPressed:
                          _confirmando || emp.estado != EstadoEmpleado.activo
                              ? null
                              : () => _confirmarEmpleado(emp),
                      child: Text(
                        emp.estado == EstadoEmpleado.activo
                            ? 'Confirmar'
                            : 'Inactivo',
                      ),
                    ),
                  ],
                ),
              ),
          ] else if (_correccionController.text.trim().length >= 3) ...[
            const SizedBox(height: 6),
            const Text(
              'Sin coincidencias todavía; sigue editando el número.',
              style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBottomActionRow() {
    final String textoEstado;
    final Color colorEstado;
    if (_mensajeConfirmado != null) {
      textoEstado = _mensajeConfirmado!;
      colorEstado = const Color(0xFF15803D);
    } else if (_mensajeManual != null) {
      textoEstado = _mensajeManual!;
      colorEstado = const Color(0xFFB45309);
    } else if (_errorCamara != null) {
      textoEstado = _errorCamara!;
      colorEstado = const Color(0xFFB91C1C);
    } else if (_controller == null) {
      textoEstado = 'Cámara en espera';
      colorEstado = const Color(0xFF64748B);
    } else if (_autoEscaneo) {
      textoEstado = 'Escaneo continuo listo';
      colorEstado = const Color(0xFF334155);
    } else {
      textoEstado = 'Modo manual • Presiona Escanear';
      colorEstado = const Color(0xFF334155);
    }

    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _mensajeConfirmado != null
                  ? const Color(0xFFF0FDF4)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _mensajeConfirmado != null
                    ? const Color(0xFF86EFAC)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                if (_autoEscaneo &&
                    _controller != null &&
                    _errorCamara == null &&
                    _mensajeConfirmado == null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Text(
                    textoEstado,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: _mensajeConfirmado != null
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: colorEstado,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (_controller != null && _errorCamara == null) ...[
          OutlinedButton.icon(
            onPressed: _inicializando
                ? null
                : () => _enfocarEnPunto(const Offset(0.5, 0.5)),
            icon: const Icon(Icons.center_focus_strong, size: 16),
            label: Text(widget.compacto ? 'Foco' : 'Enfocar'),
          ),
          const SizedBox(width: 6),
        ],
        FilledButton.icon(
          key: const Key('camera_manual_scan_button'),
          onPressed: (_inicializando ||
                  _controller == null ||
                  _errorCamara != null ||
                  _deteccionPendiente != null)
              ? null
              : () => _capturarYEscanear(desdeAutoTimer: false),
          icon: const Icon(Icons.camera_alt, size: 17),
          label: const Text('Escanear'),
        ),
      ],
    );
  }
}

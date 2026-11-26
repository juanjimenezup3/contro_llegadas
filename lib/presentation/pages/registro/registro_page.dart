import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/utils/date_time_formatter.dart';
import '../../../domain/entities/empleado.dart';
import '../../../domain/entities/llegada_detalle.dart';
import '../../../domain/entities/metodo_registro.dart';
import '../../../domain/entities/resultado_registro_llegada.dart';
import '../../../domain/services/camera_config_service.dart';
import '../../../domain/services/save_dialog_service.dart';
import '../../../domain/use_cases/escanear_cedula_use_case.dart';
import '../../../domain/use_cases/exportar_reporte_excel_use_case.dart';
import '../../../domain/use_cases/gestionar_llegadas_use_case.dart';
import '../../../domain/use_cases/obtener_llegadas_use_case.dart';
import '../../../domain/use_cases/registrar_llegada_use_case.dart';
import '../../widgets/excel_export_helper.dart';
import '../../widgets/llegada_form_dialog.dart';
import '../../widgets/llegadas_table_card.dart';
import '../../widgets/panel_escaner_camara.dart';
import '../../widgets/resultado_registro_banner.dart';

/// Pantalla operativa diaria donde conviven el escáner continuo de cámara
/// y el registro manual por cédula, últimos 4 dígitos o lector USB 2D.
class RegistroPage extends StatefulWidget {
  const RegistroPage({
    super.key,
    required this.registrarLlegadaUseCase,
    required this.obtenerLlegadasUseCase,
    required this.gestionarLlegadasUseCase,
    required this.escanearCedulaUseCase,
    required this.exportarReporteExcelUseCase,
    required this.saveDialogService,
    required this.cameraConfigService,
  });

  final RegistrarLlegadaUseCase registrarLlegadaUseCase;
  final ObtenerLlegadasUseCase obtenerLlegadasUseCase;
  final GestionarLlegadasUseCase gestionarLlegadasUseCase;
  final EscanearCedulaUseCase escanearCedulaUseCase;
  final ExportarReporteExcelUseCase exportarReporteExcelUseCase;
  final SaveDialogService saveDialogService;
  final CameraConfigService cameraConfigService;

  @override
  State<RegistroPage> createState() => _RegistroPageState();
}

class _RegistroPageState extends State<RegistroPage> {
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();

  bool _procesando = false;
  bool _cargandoLista = true;
  bool _mostrarCamara = true;
  ResultadoRegistroLlegada? _ultimoResultado;
  int? _ultimaLlegadaRegistradaId;
  List<LlegadaDetalle> _llegadasHoy = const [];
  List<Empleado> _sugerencias = const [];
  String _criterioSugerencia = '';
  int _previewRequestId = 0;

  @override
  void initState() {
    super.initState();
    _cargarLlegadasHoy();
    _cargarEstadoCamara();
  }

  Future<void> _cargarEstadoCamara() async {
    try {
      final config = await widget.cameraConfigService.cargar();
      if (!mounted) return;
      setState(() => _mostrarCamara = config.camaraActiva);
    } catch (_) {}
  }

  Future<void> _alternarCamara() async {
    final nuevoEstado = !_mostrarCamara;
    setState(() => _mostrarCamara = nuevoEstado);
    if (!nuevoEstado) {
      _inputFocusNode.requestFocus();
    }
    try {
      final actual = await widget.cameraConfigService.cargar();
      await widget.cameraConfigService.guardar(
        actual.copyWith(camaraActiva: nuevoEstado),
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _inputController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  Future<void> _cargarLlegadasHoy() async {
    final lista = await widget.obtenerLlegadasUseCase.obtenerHoy();
    if (!mounted) return;
    int? seleccionada = _ultimaLlegadaRegistradaId;
    if (seleccionada == null ||
        !lista.any((d) => d.llegada.id == seleccionada)) {
      seleccionada = lista.isNotEmpty ? lista.first.llegada.id : null;
    }
    setState(() {
      _llegadasHoy = lista;
      _ultimaLlegadaRegistradaId = seleccionada;
      _cargandoLista = false;
    });
  }

  void _limpiarSugerencias() {
    _previewRequestId++;
    _sugerencias = const [];
    _criterioSugerencia = '';
  }

  Future<void> _actualizarSugerencias(String rawInput) async {
    final requestId = ++_previewRequestId;
    final digits = rawInput.replaceAll(RegExp(r'[.\s]'), '').trim();
    final sugerencias =
        await widget.registrarLlegadaUseCase.buscarSugerencias(rawInput);
    if (!mounted || requestId != _previewRequestId) return;
    setState(() {
      _criterioSugerencia = digits;
      _sugerencias = sugerencias;
    });
  }

  Future<void> _registrarPorEntrada() async {
    if (_procesando) return;
    setState(() => _procesando = true);

    final resultado = await widget.registrarLlegadaUseCase.registrarPorEntrada(
      _inputController.text,
    );
    if (!mounted) return;

    if (resultado is RegistroExitoso) {
      _inputController.clear();
      _limpiarSugerencias();
      _ultimaLlegadaRegistradaId = resultado.llegada.id;
      await _cargarLlegadasHoy();
    } else if (resultado is! MultiplesCoincidencias) {
      _inputController.clear();
      _limpiarSugerencias();
    }

    if (!mounted) return;
    setState(() {
      _ultimoResultado = resultado;
      _procesando = false;
    });
    _inputFocusNode.requestFocus();
  }

  Future<void> _registrarCandidato(
    Empleado empleado, {
    MetodoRegistro metodo = MetodoRegistro.ultimos4,
  }) async {
    if (_procesando) return;
    setState(() => _procesando = true);

    final resultado = await widget.registrarLlegadaUseCase.registrarParaEmpleado(
      empleado,
      metodo,
    );
    if (!mounted) return;

    _inputController.clear();
    _limpiarSugerencias();
    if (resultado is RegistroExitoso) {
      _ultimaLlegadaRegistradaId = resultado.llegada.id;
      await _cargarLlegadasHoy();
    }

    if (!mounted) return;
    setState(() {
      _ultimoResultado = resultado;
      _procesando = false;
    });
    _inputFocusNode.requestFocus();
  }

  Future<void> _confirmarYRegistrarDesdeColision(
    Empleado empleado, {
    MetodoRegistro metodo = MetodoRegistro.ultimos4,
  }) async {
    if (_procesando) return;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter): () =>
              Navigator.of(dialogContext).pop(true),
          const SingleActivator(LogicalKeyboardKey.numpadEnter): () =>
              Navigator.of(dialogContext).pop(true),
        },
        child: Focus(
          autofocus: true,
          child: AlertDialog(
            key: const Key('collision_confirm_dialog'),
            title: const Text('Confirmar registro de llegada'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '¿Desea registrar la llegada para este empleado?',
                  style: TextStyle(color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                Text(
                  empleado.nombre,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Cédula: ${empleado.cedula}'
                  '${empleado.puestoTrabajo != null ? '\nPuesto: ${empleado.puestoTrabajo}' : ''}',
                  style: const TextStyle(color: Color(0xFF334155)),
                ),
              ],
            ),
            actions: [
              TextButton(
                key: const Key('collision_confirm_cancel_button'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton.icon(
                key: const Key('collision_confirm_yes_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF15803D),
                ),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                icon: const Icon(Icons.check, size: 17),
                label: const Text('Sí, registrar (Enter)'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted) return;
    if (confirmado == true) {
      await _registrarCandidato(empleado, metodo: metodo);
    } else {
      _inputFocusNode.requestFocus();
    }
  }

  Future<ResultadoRegistroLlegada> _confirmarDesdeCamara(
    Empleado empleado,
    MetodoRegistro metodo,
  ) async {
    final resultado = await widget.registrarLlegadaUseCase.registrarParaEmpleado(
      empleado,
      metodo,
    );
    if (!mounted) return resultado;

    if (resultado is RegistroExitoso) {
      _ultimaLlegadaRegistradaId = resultado.llegada.id;
      await _cargarLlegadasHoy();
    }
    if (!mounted) return resultado;
    setState(() => _ultimoResultado = resultado);
    return resultado;
  }

  Future<void> _exportarHoy() {
    final fechaHoy = DateTimeFormatter.formatDate(DateTime.now());
    return exportarReporteExcelConDialogo(
      context: context,
      exportarUseCase: widget.exportarReporteExcelUseCase,
      saveDialogService: widget.saveDialogService,
      defaultFileName: 'reporte_llegadas_$fechaHoy.xlsx',
      fecha: fechaHoy,
    );
  }

  Future<void> _editarLlegada(LlegadaDetalle detalle) async {
    final actualizado = await abrirDialogoEditarLlegada(
      context: context,
      gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
      detalle: detalle,
    );
    if (actualizado && mounted) {
      setState(() => _ultimoResultado = null);
      await _cargarLlegadasHoy();
    }
  }

  Future<void> _eliminarLlegada(LlegadaDetalle detalle) async {
    final eliminado = await confirmarYEliminarLlegada(
      context: context,
      gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
      detalle: detalle,
    );
    if (eliminado && mounted) {
      setState(() {
        _ultimoResultado = null;
        if (_ultimaLlegadaRegistradaId == detalle.llegada.id) {
          _ultimaLlegadaRegistradaId = null;
        }
      });
      await _cargarLlegadasHoy();
      _inputFocusNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hoyTexto = DateTimeFormatter.formatDateFriendly(
      DateTimeFormatter.formatDate(DateTime.now()),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final anchoDividido = constraints.maxWidth >= 820;

        if (anchoDividido && _mostrarCamara) {
          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(textTheme, hoyTexto),
                const SizedBox(height: 14),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 52,
                        child: PanelEscanerCamara(
                          escanearCedulaUseCase: widget.escanearCedulaUseCase,
                          registrarLlegadaUseCase:
                              widget.registrarLlegadaUseCase,
                          cameraConfigService: widget.cameraConfigService,
                          onConfirmarEmpleado: _confirmarDesdeCamara,
                          onYaRegistrado: (empleado, llegadaExistente) {
                            if (!mounted) return;
                            setState(() {
                              _ultimoResultado = RegistroDuplicado(
                                empleado: empleado,
                                llegadaExistente: llegadaExistente,
                              );
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        flex: 48,
                        child: SingleChildScrollView(
                          child: _buildManualAndListColumn(textTheme),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        final cameraHeight =
            (constraints.maxHeight * 0.50).clamp(360.0, 440.0);

        return SingleChildScrollView(
          padding: EdgeInsets.all(anchoDividido ? 24 : 14),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(textTheme, hoyTexto),
                  const SizedBox(height: 14),
                  if (_mostrarCamara) ...[
                    SizedBox(
                      height: cameraHeight,
                      child: PanelEscanerCamara(
                        escanearCedulaUseCase: widget.escanearCedulaUseCase,
                        registrarLlegadaUseCase: widget.registrarLlegadaUseCase,
                        cameraConfigService: widget.cameraConfigService,
                        onConfirmarEmpleado: _confirmarDesdeCamara,
                        onYaRegistrado: (empleado, llegadaExistente) {
                          if (!mounted) return;
                          setState(() {
                            _ultimoResultado = RegistroDuplicado(
                              empleado: empleado,
                              llegadaExistente: llegadaExistente,
                            );
                          });
                        },
                        compacto: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _buildManualAndListColumn(textTheme),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(TextTheme textTheme, String hoyTexto) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Registro de llegadas',
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Fecha actual: $hoyTexto',
              style: const TextStyle(color: Color(0xFF475569)),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              key: const Key('registro_scan_button'),
              onPressed: _alternarCamara,
              icon: Icon(
                _mostrarCamara
                    ? Icons.videocam_off_outlined
                    : Icons.videocam_outlined,
                size: 18,
              ),
              label: Text(
                _mostrarCamara ? 'Apagar cámara' : 'Encender cámara',
              ),
            ),
            OutlinedButton.icon(
              key: const Key('registro_export_today_button'),
              onPressed: _exportarHoy,
              icon: const Icon(Icons.table_view_outlined, size: 18),
              label: const Text('Exportar hoy (Excel)'),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 9,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Text(
                'Llegadas hoy: ${_llegadasHoy.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E3A5F),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildManualAndListColumn(TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Registro por número o lector USB 2D',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E293B),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFCBD5E1),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            size: 14,
                            color: Color(0xFF1E3A5F),
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Lector USB 2D listo',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E3A5F),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, innerConstraints) {
                    final inputField = TextField(
                      key: const Key('registro_input_field'),
                      controller: _inputController,
                      focusNode: _inputFocusNode,
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      onChanged: _actualizarSugerencias,
                      onSubmitted: (_) => _registrarPorEntrada(),
                      decoration: const InputDecoration(
                        hintText: 'Cédula, últimos 4 dígitos o lector USB',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                    );
                    final submitButton = SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        key: const Key('registro_submit_button'),
                        onPressed:
                            _procesando ? null : _registrarPorEntrada,
                        icon: const Icon(Icons.how_to_reg),
                        label: const Text('Registrar llegada'),
                      ),
                    );

                    if (innerConstraints.maxWidth >= 420) {
                      return Row(
                        children: [
                          Expanded(child: inputField),
                          const SizedBox(width: 10),
                          submitButton,
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        inputField,
                        const SizedBox(height: 10),
                        submitButton,
                      ],
                    );
                  },
                ),
                if (_criterioSugerencia.length >= 3 &&
                    RegExp(r'^\d+$').hasMatch(_criterioSugerencia))
                  _buildSugerenciasPanel(),
              ],
            ),
          ),
        ),
        if (_ultimoResultado != null) ...[
          const SizedBox(height: 14),
          ResultadoRegistroBanner(
            resultado: _ultimoResultado!,
            onSeleccionarEmpleado: (emp) =>
                _confirmarYRegistrarDesdeColision(emp),
            onEliminarRegistro: _ultimoResultado is RegistroExitoso
                ? () {
                    final exito = _ultimoResultado! as RegistroExitoso;
                    _eliminarLlegada(
                      LlegadaDetalle(
                        llegada: exito.llegada,
                        empleado: exito.empleado,
                      ),
                    );
                  }
                : null,
          ),
        ],
        const SizedBox(height: 18),
        Text(
          'Llegadas registradas hoy',
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: const Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 10),
        if (_cargandoLista)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else
          LlegadasTableCard(
            llegadas: _llegadasHoy,
            mostrarOrden: true,
            llegadaSeleccionadaId: _ultimaLlegadaRegistradaId,
            emptyMessage: 'Aún no hay llegadas registradas hoy.',
            onEditar: _editarLlegada,
            onEliminar: _eliminarLlegada,
          ),
      ],
    );
  }

  Widget _buildSugerenciasPanel() {
    if (_sugerencias.isEmpty) {
      if (_criterioSugerencia.length < 4) {
        return const SizedBox.shrink();
      }
      return Padding(
        key: const Key('registro_sugerencias_panel'),
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          'Sin coincidencias para "$_criterioSugerencia".',
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
          ),
        ),
      );
    }

    final metodo = _criterioSugerencia.length == 4
        ? MetodoRegistro.ultimos4
        : MetodoRegistro.cedula;

    return Container(
      key: const Key('registro_sugerencias_panel'),
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _sugerencias.length == 1
                ? 'Coincidencia encontrada:'
                : 'Posibles coincidencias (${_sugerencias.length}):',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 8),
          for (final emp in _sugerencias)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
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
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Cédula: ${emp.cedula}'
                          '${emp.puestoTrabajo != null ? ' • ${emp.puestoTrabajo}' : ''}'
                          '${emp.estado == EstadoEmpleado.inactivo ? ' • INACTIVO' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: emp.estado == EstadoEmpleado.inactivo
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.tonal(
                    onPressed: _procesando ||
                            emp.estado != EstadoEmpleado.activo
                        ? null
                        : () {
                            if (_sugerencias.length > 1) {
                              _confirmarYRegistrarDesdeColision(
                                emp,
                                metodo: metodo,
                              );
                            } else {
                              _registrarCandidato(emp, metodo: metodo);
                            }
                          },
                    child: Text(
                      emp.estado == EstadoEmpleado.activo
                          ? 'Registrar'
                          : 'Inactivo',
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

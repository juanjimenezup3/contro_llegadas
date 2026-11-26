import 'package:flutter/material.dart';

import '../../../core/utils/date_time_formatter.dart';
import '../../../domain/entities/llegada_detalle.dart';
import '../../../domain/services/save_dialog_service.dart';
import '../../../domain/use_cases/exportar_reporte_excel_use_case.dart';
import '../../../domain/use_cases/gestionar_llegadas_use_case.dart';
import '../../../domain/use_cases/obtener_llegadas_use_case.dart';
import '../../widgets/excel_export_helper.dart';
import '../../widgets/llegada_form_dialog.dart';
import '../../widgets/llegadas_table_card.dart';

/// Pantalla de consulta de historial de llegadas y exportación de reportes a Excel.
class HistorialPage extends StatefulWidget {
  const HistorialPage({
    super.key,
    required this.obtenerLlegadasUseCase,
    required this.gestionarLlegadasUseCase,
    required this.exportarReporteExcelUseCase,
    required this.saveDialogService,
  });

  final ObtenerLlegadasUseCase obtenerLlegadasUseCase;
  final GestionarLlegadasUseCase gestionarLlegadasUseCase;
  final ExportarReporteExcelUseCase exportarReporteExcelUseCase;
  final SaveDialogService saveDialogService;

  @override
  State<HistorialPage> createState() => _HistorialPageState();
}

class _HistorialPageState extends State<HistorialPage> {
  final TextEditingController _searchController = TextEditingController();

  bool _cargando = true;
  bool _exportando = false;
  String? _fechaSeleccionada;
  List<LlegadaDetalle> _llegadas = const [];

  @override
  void initState() {
    super.initState();
    _fechaSeleccionada = DateTimeFormatter.formatDate(DateTime.now());
    _cargarHistorial();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _cargarHistorial() async {
    final resultado = await widget.obtenerLlegadasUseCase.obtenerHistorial(
      fecha: _fechaSeleccionada,
      filtroTexto: _searchController.text,
    );
    if (!mounted) return;
    setState(() {
      _llegadas = resultado;
      _cargando = false;
    });
  }

  Future<void> _seleccionarFecha() async {
    final inicial = _fechaSeleccionada != null
        ? DateTime.tryParse(_fechaSeleccionada!) ?? DateTime.now()
        : DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: inicial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      _fechaSeleccionada = DateTimeFormatter.formatDate(elegida);
      _cargando = true;
    });
    await _cargarHistorial();
  }

  Future<void> _exportarExcel() async {
    if (_exportando) return;
    setState(() => _exportando = true);

    final sufijo = _fechaSeleccionada ?? 'completo';
    await exportarReporteExcelConDialogo(
      context: context,
      exportarUseCase: widget.exportarReporteExcelUseCase,
      saveDialogService: widget.saveDialogService,
      defaultFileName: 'reporte_llegadas_$sufijo.xlsx',
      fecha: _fechaSeleccionada,
      filtroTexto: _searchController.text,
    );

    if (mounted) {
      setState(() => _exportando = false);
    }
  }

  Future<void> _crearLlegada() async {
    final creado = await abrirDialogoCrearLlegada(
      context: context,
      gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
      fechaInicial: _fechaSeleccionada,
    );
    if (creado && mounted) {
      await _cargarHistorial();
    }
  }

  Future<void> _editarLlegada(LlegadaDetalle detalle) async {
    final actualizado = await abrirDialogoEditarLlegada(
      context: context,
      gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
      detalle: detalle,
    );
    if (actualizado && mounted) {
      await _cargarHistorial();
    }
  }

  Future<void> _eliminarLlegada(LlegadaDetalle detalle) async {
    final eliminado = await confirmarYEliminarLlegada(
      context: context,
      gestionarLlegadasUseCase: widget.gestionarLlegadasUseCase,
      detalle: detalle,
    );
    if (eliminado && mounted) {
      await _cargarHistorial();
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hoyIso = DateTimeFormatter.formatDate(DateTime.now());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Historial de llegadas',
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Registros: ${_llegadas.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                      OutlinedButton.icon(
                        key: const Key('historial_add_button'),
                        onPressed: _crearLlegada,
                        icon: const Icon(Icons.add),
                        label: const Text('Nueva llegada'),
                      ),
                      FilledButton.icon(
                        key: const Key('historial_export_excel_button'),
                        onPressed: _exportando ? null : _exportarExcel,
                        icon: const Icon(Icons.file_download_outlined),
                        label: Text(
                          _exportando ? 'Exportando...' : 'Exportar a Excel',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 320,
                    child: TextField(
                      key: const Key('historial_search_field'),
                      controller: _searchController,
                      onChanged: (_) => _cargarHistorial(),
                      decoration: const InputDecoration(
                        hintText: 'Buscar por nombre o cédula...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('Hoy'),
                    selected: _fechaSeleccionada == hoyIso,
                    onSelected: (_) {
                      setState(() {
                        _fechaSeleccionada = hoyIso;
                        _cargando = true;
                      });
                      _cargarHistorial();
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Todas'),
                    selected: _fechaSeleccionada == null,
                    onSelected: (_) {
                      setState(() {
                        _fechaSeleccionada = null;
                        _cargando = true;
                      });
                      _cargarHistorial();
                    },
                  ),
                  OutlinedButton.icon(
                    onPressed: _seleccionarFecha,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(
                      _fechaSeleccionada != null
                          ? DateTimeFormatter.formatDateFriendly(
                              _fechaSeleccionada!,
                            )
                          : 'Elegir fecha',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_cargando)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                LlegadasTableCard(
                  llegadas: _llegadas,
                  mostrarFecha: true,
                  mostrarOrden: true,
                  onEditar: _editarLlegada,
                  onEliminar: _eliminarLlegada,
                  emptyMessage:
                      'No hay llegadas registradas para el filtro seleccionado.',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

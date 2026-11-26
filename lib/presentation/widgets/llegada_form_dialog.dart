import 'package:flutter/material.dart';

import '../../core/errors/app_exception.dart';
import '../../core/utils/date_time_formatter.dart';
import '../../domain/entities/empleado.dart';
import '../../domain/entities/llegada_detalle.dart';
import '../../domain/entities/metodo_registro.dart';
import '../../domain/use_cases/gestionar_llegadas_use_case.dart';

/// Abre el diálogo modal para crear manualmente una llegada.
Future<bool> abrirDialogoCrearLlegada({
  required BuildContext context,
  required GestionarLlegadasUseCase gestionarLlegadasUseCase,
  String? fechaInicial,
}) async {
  final empleados = await gestionarLlegadasUseCase.listarEmpleados();
  if (!context.mounted) return false;
  if (empleados.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No hay empleados registrados para asociar la llegada.'),
      ),
    );
    return false;
  }

  final guardado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => LlegadaFormDialog(
      empleados: empleados,
      fechaInicial: fechaInicial,
      onGuardar: ({
        required empleadoId,
        required fecha,
        required hora,
        required metodo,
      }) =>
          gestionarLlegadasUseCase.crearManual(
        empleadoId: empleadoId,
        fecha: fecha,
        hora: hora,
        metodo: metodo,
      ),
    ),
  );
  if (guardado == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Llegada registrada correctamente.')),
    );
  }
  return guardado == true;
}

/// Abre el diálogo modal para editar una llegada existente.
Future<bool> abrirDialogoEditarLlegada({
  required BuildContext context,
  required GestionarLlegadasUseCase gestionarLlegadasUseCase,
  required LlegadaDetalle detalle,
}) async {
  final llegadaId = detalle.llegada.id;
  if (llegadaId == null) return false;

  final empleados = await gestionarLlegadasUseCase.listarEmpleados();
  if (!context.mounted) return false;

  final guardado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => LlegadaFormDialog(
      empleados: empleados,
      detalleInicial: detalle,
      onGuardar: ({
        required empleadoId,
        required fecha,
        required hora,
        required metodo,
      }) =>
          gestionarLlegadasUseCase.actualizar(
        llegadaId: llegadaId,
        empleadoId: empleadoId,
        fecha: fecha,
        hora: hora,
        metodo: metodo,
      ),
    ),
  );
  if (guardado == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Llegada actualizada correctamente.')),
    );
  }
  return guardado == true;
}

/// Solicita confirmación al usuario y elimina una llegada de SQLite.
Future<bool> confirmarYEliminarLlegada({
  required BuildContext context,
  required GestionarLlegadasUseCase gestionarLlegadasUseCase,
  required LlegadaDetalle detalle,
}) async {
  final llegadaId = detalle.llegada.id;
  if (llegadaId == null) return false;

  final fechaTexto = DateTimeFormatter.formatDateFriendly(detalle.llegada.fecha);
  final horaTexto = DateTimeFormatter.formatTime12h(detalle.llegada.hora);

  final confirmado = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Eliminar llegada'),
      content: Text(
        '¿Eliminar el registro de llegada de ${detalle.empleado.nombre} '
        '(C.C. ${detalle.empleado.cedula}) del $fechaTexto a las $horaTexto?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('llegada_confirm_delete_button'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFB91C1C),
          ),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );

  if (confirmado != true || !context.mounted) return false;

  try {
    await gestionarLlegadasUseCase.eliminar(llegadaId);
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Llegada de ${detalle.empleado.nombre} eliminada.'),
      ),
    );
    return true;
  } on AppException catch (error) {
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.message)),
    );
    return false;
  } catch (error) {
    if (!context.mounted) return false;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('No se pudo eliminar la llegada: $error')),
    );
    return false;
  }
}

/// Diálogo modal reutilizable para crear o editar una llegada local.
class LlegadaFormDialog extends StatefulWidget {
  const LlegadaFormDialog({
    super.key,
    required this.empleados,
    this.detalleInicial,
    this.fechaInicial,
    required this.onGuardar,
  });

  final List<Empleado> empleados;
  final LlegadaDetalle? detalleInicial;
  final String? fechaInicial;
  final Future<void> Function({
    required int empleadoId,
    required String fecha,
    required String hora,
    required MetodoRegistro metodo,
  }) onGuardar;

  @override
  State<LlegadaFormDialog> createState() => _LlegadaFormDialogState();
}

class _LlegadaFormDialogState extends State<LlegadaFormDialog> {
  final TextEditingController _filtroController = TextEditingController();
  late final TextEditingController _fechaController;
  late final TextEditingController _horaController;

  int? _empleadoIdSeleccionado;
  late MetodoRegistro _metodo;
  bool _guardando = false;
  String? _errorMensaje;

  @override
  void initState() {
    super.initState();
    final inicial = widget.detalleInicial;
    final ahora = DateTime.now();

    _fechaController = TextEditingController(
      text: inicial?.llegada.fecha ??
          widget.fechaInicial ??
          DateTimeFormatter.formatDate(ahora),
    );
    _horaController = TextEditingController(
      text: inicial?.llegada.hora ?? DateTimeFormatter.formatTime(ahora),
    );
    _metodo = inicial?.llegada.metodo ?? MetodoRegistro.cedula;

    if (inicial != null) {
      _empleadoIdSeleccionado = inicial.llegada.empleadoId;
    } else {
      final activos = widget.empleados
          .where((e) => e.id != null && e.estado == EstadoEmpleado.activo)
          .toList();
      if (activos.isNotEmpty) {
        _empleadoIdSeleccionado = activos.first.id;
      } else {
        final conId = widget.empleados.where((e) => e.id != null).toList();
        _empleadoIdSeleccionado = conId.isNotEmpty ? conId.first.id : null;
      }
    }
  }

  @override
  void dispose() {
    _filtroController.dispose();
    _fechaController.dispose();
    _horaController.dispose();
    super.dispose();
  }

  List<Empleado> _empleadosVisibles() {
    final query = _filtroController.text.trim().toUpperCase();
    final base = widget.empleados.where((e) => e.id != null).toList();
    if (query.isEmpty) {
      return base;
    }

    final filtrados = base.where((emp) {
      if (emp.id == _empleadoIdSeleccionado) return true;
      return emp.nombre.toUpperCase().contains(query) ||
          emp.cedula.contains(query);
    }).toList();
    return filtrados;
  }

  Future<void> _elegirFecha() async {
    final actual =
        DateTime.tryParse(_fechaController.text.trim()) ?? DateTime.now();
    final elegida = await showDatePicker(
      context: context,
      initialDate: actual,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );
    if (elegida == null || !mounted) return;
    setState(() {
      _fechaController.text = DateTimeFormatter.formatDate(elegida);
    });
  }

  Future<void> _elegirHora() async {
    final partes = _horaController.text.trim().split(':');
    final initialTime = (partes.length >= 2)
        ? TimeOfDay(
            hour: (int.tryParse(partes[0]) ?? 7).clamp(0, 23),
            minute: (int.tryParse(partes[1]) ?? 0).clamp(0, 59),
          )
        : TimeOfDay.now();

    final elegida = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
    if (elegida == null || !mounted) return;
    final hh = elegida.hour.toString().padLeft(2, '0');
    final mm = elegida.minute.toString().padLeft(2, '0');
    setState(() {
      _horaController.text = '$hh:$mm:00';
    });
  }

  Future<void> _submit() async {
    if (_guardando) return;
    final empId = _empleadoIdSeleccionado;
    if (empId == null) {
      setState(() => _errorMensaje = 'Seleccione un empleado.');
      return;
    }

    setState(() {
      _guardando = true;
      _errorMensaje = null;
    });

    try {
      await widget.onGuardar(
        empleadoId: empId,
        fecha: _fechaController.text,
        hora: _horaController.text,
        metodo: _metodo,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMensaje = error.message;
        _guardando = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMensaje = 'No se pudo guardar la llegada: $error';
        _guardando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final esEdicion = widget.detalleInicial != null;
    final visibles = _empleadosVisibles();
    final dropdownValue =
        visibles.any((e) => e.id == _empleadoIdSeleccionado)
            ? _empleadoIdSeleccionado
            : null;

    return AlertDialog(
      title: Text(esEdicion ? 'Editar llegada' : 'Nueva llegada manual'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('llegada_form_empleado_filter'),
                controller: _filtroController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Filtrar empleado por nombre o cédula',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                key: const Key('llegada_form_empleado'),
                initialValue: dropdownValue,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Empleado *',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final emp in visibles)
                    DropdownMenuItem<int>(
                      value: emp.id,
                      child: Text(
                        '${emp.nombre} (${emp.cedula})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _empleadoIdSeleccionado = value);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('llegada_form_fecha'),
                      controller: _fechaController,
                      decoration: InputDecoration(
                        labelText: 'Fecha (YYYY-MM-DD) *',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: 'Elegir fecha',
                          onPressed: _elegirFecha,
                          icon: const Icon(Icons.calendar_today_outlined),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const Key('llegada_form_hora'),
                      controller: _horaController,
                      decoration: InputDecoration(
                        labelText: 'Hora 24h (HH:mm:ss) *',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: 'Elegir hora',
                          onPressed: _elegirHora,
                          icon: const Icon(Icons.access_time),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MetodoRegistro>(
                key: const Key('llegada_form_metodo'),
                initialValue: _metodo,
                decoration: const InputDecoration(
                  labelText: 'Método de registro',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: MetodoRegistro.cedula,
                    child: Text('CEDULA'),
                  ),
                  DropdownMenuItem(
                    value: MetodoRegistro.ultimos4,
                    child: Text('ULTIMOS_4'),
                  ),
                  DropdownMenuItem(
                    value: MetodoRegistro.escaner,
                    child: Text('ESCANER'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _metodo = value);
                  }
                },
              ),
              if (_errorMensaje != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Text(
                    _errorMensaje!,
                    style: const TextStyle(
                      color: Color(0xFF991B1B),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          key: const Key('llegada_form_submit'),
          onPressed: _guardando ? null : _submit,
          icon: Icon(esEdicion ? Icons.save_outlined : Icons.check),
          label: Text(
            _guardando
                ? 'Guardando...'
                : esEdicion
                    ? 'Guardar cambios'
                    : 'Crear llegada',
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/entities/empleado.dart';

/// Diálogo modal reutilizable para crear o editar un empleado local.
class EmpleadoFormDialog extends StatefulWidget {
  const EmpleadoFormDialog({
    super.key,
    this.empleadoInicial,
    this.puestosSugeridos = const [],
    required this.onGuardar,
  });

  final Empleado? empleadoInicial;
  final List<String> puestosSugeridos;
  final Future<void> Function({
    required String cedula,
    required String nombre,
    String? puestoTrabajo,
    required EstadoEmpleado estado,
  }) onGuardar;

  @override
  State<EmpleadoFormDialog> createState() => _EmpleadoFormDialogState();
}

class _EmpleadoFormDialogState extends State<EmpleadoFormDialog> {
  late final TextEditingController _cedulaController;
  late final TextEditingController _nombreController;
  late final TextEditingController _puestoController;
  late EstadoEmpleado _estado;

  bool _guardando = false;
  String? _errorMensaje;

  @override
  void initState() {
    super.initState();
    final inicial = widget.empleadoInicial;
    _cedulaController = TextEditingController(text: inicial?.cedula ?? '');
    _nombreController = TextEditingController(text: inicial?.nombre ?? '');
    _puestoController = TextEditingController(
      text: inicial?.puestoTrabajo ?? '',
    );
    _estado = inicial?.estado ?? EstadoEmpleado.activo;
  }

  @override
  void dispose() {
    _cedulaController.dispose();
    _nombreController.dispose();
    _puestoController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_guardando) return;
    setState(() {
      _guardando = true;
      _errorMensaje = null;
    });

    try {
      await widget.onGuardar(
        cedula: _cedulaController.text,
        nombre: _nombreController.text,
        puestoTrabajo: _puestoController.text,
        estado: _estado,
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
        _errorMensaje = 'No se pudo guardar el empleado: $error';
        _guardando = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final esEdicion = widget.empleadoInicial != null;

    return AlertDialog(
      title: Text(esEdicion ? 'Editar empleado' : 'Nuevo empleado'),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('empleado_form_cedula'),
                controller: _cedulaController,
                autofocus: !esEdicion,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.\s]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Número de cédula *',
                  hintText: 'Ej: 1035865406',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('empleado_form_nombre'),
                controller: _nombreController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo *',
                  hintText: 'Ej: PEREZ GOMEZ JUAN',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('empleado_form_puesto'),
                controller: _puestoController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Puesto de trabajo',
                  hintText: 'Ej: TAQUILLEROS',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.puestosSugeridos.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final puesto in widget.puestosSugeridos)
                      ActionChip(
                        label: Text(
                          puesto,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                        onPressed: () {
                          _puestoController.text = puesto;
                        },
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              const Text(
                'Estado',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF334155),
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<EstadoEmpleado>(
                segments: const [
                  ButtonSegment<EstadoEmpleado>(
                    value: EstadoEmpleado.activo,
                    label: Text('ACTIVO'),
                  ),
                  ButtonSegment<EstadoEmpleado>(
                    value: EstadoEmpleado.inactivo,
                    label: Text('INACTIVO'),
                  ),
                ],
                selected: {_estado},
                onSelectionChanged: (selection) {
                  setState(() => _estado = selection.first);
                },
              ),
              if (_errorMensaje != null) ...[
                const SizedBox(height: 14),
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
                      fontWeight: FontWeight.w500,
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
        FilledButton(
          key: const Key('empleado_form_submit'),
          onPressed: _guardando ? null : _submit,
          child: Text(_guardando ? 'Guardando...' : 'Guardar'),
        ),
      ],
    );
  }
}

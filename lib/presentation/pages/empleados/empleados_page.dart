import 'package:flutter/material.dart';

import '../../../domain/entities/empleado.dart';
import '../../../domain/entities/resultado_eliminacion_empleado.dart';
import '../../../domain/use_cases/gestionar_empleados_use_case.dart';
import '../../widgets/empleado_form_dialog.dart';

/// Pantalla de consulta, búsqueda y CRUD completo de empleados locales.
class EmpleadosPage extends StatefulWidget {
  const EmpleadosPage({
    super.key,
    required this.gestionarEmpleadosUseCase,
    this.onEmpleadosActualizados,
  });

  final GestionarEmpleadosUseCase gestionarEmpleadosUseCase;
  final VoidCallback? onEmpleadosActualizados;

  @override
  State<EmpleadosPage> createState() => _EmpleadosPageState();
}

class _EmpleadosPageState extends State<EmpleadosPage> {
  final TextEditingController _searchController = TextEditingController();

  bool _cargando = true;
  EstadoEmpleado? _filtroEstado;
  List<Empleado> _empleados = const [];

  @override
  void initState() {
    super.initState();
    _cargarEmpleados();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _cargarEmpleados() async {
    final lista = await widget.gestionarEmpleadosUseCase.listar(
      filtroTexto: _searchController.text,
      filtroEstado: _filtroEstado,
    );
    if (!mounted) return;
    setState(() {
      _empleados = lista;
      _cargando = false;
    });
  }

  Future<void> _cambiarEstado(Empleado empleado, bool activo) async {
    final nuevoEstado = activo ? EstadoEmpleado.activo : EstadoEmpleado.inactivo;
    await widget.gestionarEmpleadosUseCase.cambiarEstado(empleado, nuevoEstado);
    await _cargarEmpleados();
    widget.onEmpleadosActualizados?.call();
  }

  Future<void> _abrirFormulario({Empleado? empleado}) async {
    final puestos =
        await widget.gestionarEmpleadosUseCase.obtenerPuestosDisponibles();
    if (!mounted) return;

    final guardado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EmpleadoFormDialog(
        empleadoInicial: empleado,
        puestosSugeridos: puestos,
        onGuardar: ({
          required String cedula,
          required String nombre,
          String? puestoTrabajo,
          required EstadoEmpleado estado,
        }) async {
          if (empleado == null) {
            await widget.gestionarEmpleadosUseCase.crear(
              cedula: cedula,
              nombre: nombre,
              puestoTrabajo: puestoTrabajo,
              estado: estado,
            );
          } else {
            await widget.gestionarEmpleadosUseCase.actualizar(
              original: empleado,
              cedula: cedula,
              nombre: nombre,
              puestoTrabajo: puestoTrabajo,
              estado: estado,
            );
          }
        },
      ),
    );

    if (guardado != true || !mounted) return;
    await _cargarEmpleados();
    widget.onEmpleadosActualizados?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          empleado == null
              ? 'Empleado creado correctamente.'
              : 'Empleado actualizado correctamente.',
        ),
      ),
    );
  }

  Future<void> _confirmarEliminar(Empleado empleado) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar empleado'),
        content: Text(
          '¿Seguro que deseas eliminar a ${empleado.nombre} (${empleado.cedula})?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const Key('empleado_confirm_delete_button'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;

    final resultado = await widget.gestionarEmpleadosUseCase.eliminar(empleado);
    if (!mounted) return;

    switch (resultado) {
      case EliminacionExitosa():
        await _cargarEmpleados();
        widget.onEmpleadosActualizados?.call();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Empleado eliminado.')),
        );
      case EliminacionBloqueadaPorHistorial(:final totalLlegadas):
        await _mostrarBloqueoPorHistorial(empleado, totalLlegadas);
    }
  }

  Future<void> _mostrarBloqueoPorHistorial(
    Empleado empleado,
    int totalLlegadas,
  ) async {
    final marcarInactivo = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('No se puede eliminar'),
        content: Text(
          '${empleado.nombre} tiene $totalLlegadas llegada(s) registrada(s) '
          'en el historial.\n\n'
          'Para conservar la integridad del historial no se puede borrar '
          'permanentemente, pero puedes marcarlo como INACTIVO.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cerrar'),
          ),
          if (empleado.estado == EstadoEmpleado.activo)
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Marcar como INACTIVO'),
            ),
        ],
      ),
    );

    if (marcarInactivo == true && mounted) {
      await _cambiarEstado(empleado, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Empleados',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  Text(
                    'Mostrando: ${_empleados.length}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                  const SizedBox(width: 14),
                  FilledButton.icon(
                    key: const Key('empleados_add_button'),
                    onPressed: () => _abrirFormulario(),
                    icon: const Icon(Icons.person_add_outlined),
                    label: const Text('Nuevo empleado'),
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
                    width: 340,
                    child: TextField(
                      key: const Key('empleados_search_field'),
                      controller: _searchController,
                      onChanged: (_) => _cargarEmpleados(),
                      decoration: const InputDecoration(
                        hintText: 'Buscar por nombre, cédula o puesto...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  SegmentedButton<EstadoEmpleado?>(
                    segments: const [
                      ButtonSegment<EstadoEmpleado?>(
                        value: null,
                        label: Text('Todos'),
                      ),
                      ButtonSegment<EstadoEmpleado?>(
                        value: EstadoEmpleado.activo,
                        label: Text('Activos'),
                      ),
                      ButtonSegment<EstadoEmpleado?>(
                        value: EstadoEmpleado.inactivo,
                        label: Text('Inactivos'),
                      ),
                    ],
                    selected: {_filtroEstado},
                    onSelectionChanged: (selection) {
                      setState(() => _filtroEstado = selection.first);
                      _cargarEmpleados();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: _cargando
                    ? const Center(child: CircularProgressIndicator())
                    : _empleados.isEmpty
                        ? const Card(
                            child: Center(
                              child: Text(
                                'No se encontraron empleados con el filtro aplicado.',
                                style: TextStyle(color: Color(0xFF64748B)),
                              ),
                            ),
                          )
                        : Card(
                            child: ListView.separated(
                              itemCount: _empleados.length,
                              separatorBuilder: (_, _) => const Divider(
                                height: 1,
                                color: Color(0xFFE2E8F0),
                              ),
                              itemBuilder: (context, index) {
                                final empleado = _empleados[index];
                                final esActivo =
                                    empleado.estado == EstadoEmpleado.activo;
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 6,
                                  ),
                                  title: Text(
                                    empleado.nombre,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Cédula: ${empleado.cedula}'
                                    '${empleado.puestoTrabajo != null ? ' • ${empleado.puestoTrabajo}' : ''}',
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: esActivo
                                              ? const Color(0xFFECFDF5)
                                              : const Color(0xFFFEF2F2),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          empleado.estado.codigo,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: esActivo
                                                ? const Color(0xFF15803D)
                                                : const Color(0xFFB91C1C),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Switch(
                                        value: esActivo,
                                        onChanged: (value) =>
                                            _cambiarEstado(empleado, value),
                                      ),
                                      IconButton(
                                        key: Key(
                                          'empleado_edit_${empleado.cedula}',
                                        ),
                                        tooltip: 'Editar empleado',
                                        icon: const Icon(Icons.edit_outlined),
                                        onPressed: () => _abrirFormulario(
                                          empleado: empleado,
                                        ),
                                      ),
                                      IconButton(
                                        key: Key(
                                          'empleado_delete_${empleado.cedula}',
                                        ),
                                        tooltip: 'Eliminar empleado',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Color(0xFFB91C1C),
                                        ),
                                        onPressed: () =>
                                            _confirmarEliminar(empleado),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

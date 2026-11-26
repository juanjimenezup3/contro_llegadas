import 'package:flutter/material.dart';

import '../../core/utils/date_time_formatter.dart';
import '../../domain/entities/llegada_detalle.dart';
import '../../domain/entities/metodo_registro.dart';

/// Listado reutilizable de llegadas registradas para hoy o historial.
class LlegadasTableCard extends StatelessWidget {
  const LlegadasTableCard({
    super.key,
    required this.llegadas,
    required this.emptyMessage,
    this.mostrarFecha = false,
    this.mostrarOrden = false,
    this.llegadaSeleccionadaId,
    this.onEditar,
    this.onEliminar,
  });

  final List<LlegadaDetalle> llegadas;
  final String emptyMessage;
  final bool mostrarFecha;
  final bool mostrarOrden;
  final int? llegadaSeleccionadaId;
  final void Function(LlegadaDetalle detalle)? onEditar;
  final void Function(LlegadaDetalle detalle)? onEliminar;

  @override
  Widget build(BuildContext context) {
    if (llegadas.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Text(
              emptyMessage,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 15),
            ),
          ),
        ),
      );
    }

    return Card(
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: llegadas.length,
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
        itemBuilder: (context, index) {
          final item = llegadas[index];
          final hora12 = DateTimeFormatter.formatTime12h(item.llegada.hora);
          final fechaAmigable =
              DateTimeFormatter.formatDateFriendly(item.llegada.fecha);
          final numeroOrden = llegadas.length - index;
          final seleccionado = item.llegada.id != null &&
              item.llegada.id == llegadaSeleccionadaId;

          return Container(
            decoration: BoxDecoration(
              color: seleccionado ? const Color(0xFFEFF6FF) : null,
              border: Border(
                left: BorderSide(
                  color: seleccionado
                      ? const Color(0xFF2563EB)
                      : Colors.transparent,
                  width: 4,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                if (mostrarOrden) ...[
                  Container(
                    width: 30,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: seleccionado
                          ? const Color(0xFFDBEAFE)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '#$numeroOrden',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: seleccionado
                            ? const Color(0xFF1D4ED8)
                            : const Color(0xFF475569),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                SizedBox(
                  width: mostrarFecha ? 124 : 78,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (mostrarFecha)
                        Text(
                          fechaAmigable,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      Text(
                        hora12,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        item.llegada.hora,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            item.empleado.nombre,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          if (seleccionado)
                            Container(
                              key: Key(
                                'llegada_selected_badge_${item.llegada.id}',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2563EB),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Último',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      Text(
                        'Cédula: ${item.empleado.cedula}'
                        '${item.empleado.puestoTrabajo != null ? ' • ${item.empleado.puestoTrabajo}' : ''}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                  ),
                  child: Text(
                    _labelMetodo(item.llegada.metodo),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),
                if (onEditar != null && item.llegada.id != null) ...[
                  const SizedBox(width: 2),
                  IconButton(
                    key: Key('llegada_edit_${item.llegada.id}'),
                    tooltip: 'Editar llegada',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    onPressed: () => onEditar!(item),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                  ),
                ],
                if (onEliminar != null && item.llegada.id != null)
                  IconButton(
                    key: Key('llegada_delete_${item.llegada.id}'),
                    tooltip: 'Eliminar llegada',
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    color: const Color(0xFFB91C1C),
                    onPressed: () => onEliminar!(item),
                    icon: const Icon(Icons.delete_outline, size: 18),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _labelMetodo(MetodoRegistro metodo) {
    return switch (metodo) {
      MetodoRegistro.escaner => 'ESCANER',
      MetodoRegistro.cedula => 'CEDULA',
      MetodoRegistro.ultimos4 => 'ULTIMOS_4',
    };
  }
}

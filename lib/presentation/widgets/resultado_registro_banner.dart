import 'package:flutter/material.dart';

import '../../core/utils/date_time_formatter.dart';
import '../../domain/entities/empleado.dart';
import '../../domain/entities/metodo_registro.dart';
import '../../domain/entities/resultado_registro_llegada.dart';

/// Tarjeta contextual que presenta el resultado de un intento de registro de llegada.
class ResultadoRegistroBanner extends StatelessWidget {
  const ResultadoRegistroBanner({
    super.key,
    required this.resultado,
    required this.onSeleccionarEmpleado,
    this.onEliminarRegistro,
  });

  final ResultadoRegistroLlegada resultado;
  final ValueChanged<Empleado> onSeleccionarEmpleado;
  final VoidCallback? onEliminarRegistro;

  @override
  Widget build(BuildContext context) {
    return switch (resultado) {
      RegistroExitoso(:final empleado, :final llegada) => _BannerContainer(
        backgroundColor: const Color(0xFFECFDF5),
        borderColor: const Color(0xFF86EFAC),
        icon: Icons.check_circle_outline,
        iconColor: const Color(0xFF15803D),
        title: '✓ Llegada registrada',
        titleColor: const Color(0xFF14532D),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              empleado.nombre,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Cédula: ${empleado.cedula}'
              '${empleado.puestoTrabajo != null ? ' • ${empleado.puestoTrabajo}' : ''}',
              style: const TextStyle(color: Color(0xFF334155)),
            ),
            const SizedBox(height: 4),
            Text(
              'Hora: ${DateTimeFormatter.formatTime12h(llegada.hora)} '
              '(${llegada.hora}) • Método: ${_labelMetodo(llegada.metodo)}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF166534),
              ),
            ),
            if (onEliminarRegistro != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('banner_delete_last_button'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFB91C1C),
                  side: const BorderSide(color: Color(0xFFFCA5A5)),
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: onEliminarRegistro,
                icon: const Icon(Icons.delete_outline, size: 17),
                label: const Text('Borrar registro'),
              ),
            ],
          ],
        ),
      ),
      RegistroDuplicado(:final empleado, :final llegadaExistente) =>
        _BannerContainer(
          backgroundColor: const Color(0xFFFFFBEB),
          borderColor: const Color(0xFFFCD34D),
          icon: Icons.warning_amber_rounded,
          iconColor: const Color(0xFFB45309),
          title: '⚠️ Llegada ya registrada',
          titleColor: const Color(0xFF92400E),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                empleado.nombre,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Hoy: ${DateTimeFormatter.formatTime12h(llegadaExistente.hora)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF92400E),
                ),
              ),
            ],
          ),
        ),
      MultiplesCoincidencias(:final criterio, :final candidatos) =>
        _BannerContainer(
          backgroundColor: const Color(0xFFEFF6FF),
          borderColor: const Color(0xFF93C5FD),
          icon: Icons.people_outline,
          iconColor: const Color(0xFF1D4ED8),
          title:
              'Se encontraron ${candidatos.length} empleados terminados en "$criterio"',
          titleColor: const Color(0xFF1E3A8A),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Por seguridad no se registró automáticamente. '
                'Seleccione el empleado correcto o digite la cédula completa:',
                style: TextStyle(color: Color(0xFF1E293B)),
              ),
              const SizedBox(height: 12),
              for (final candidato in candidatos)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              candidato.nombre,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'Cédula: ${candidato.cedula}'
                              '${candidato.puestoTrabajo != null ? ' • ${candidato.puestoTrabajo}' : ''}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: candidato.estado == EstadoEmpleado.activo
                            ? () => onSeleccionarEmpleado(candidato)
                            : null,
                        child: Text(
                          candidato.estado == EstadoEmpleado.activo
                              ? 'Registrar'
                              : 'Inactivo',
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      EmpleadoNoEncontrado(:final criterio) => _BannerContainer(
        backgroundColor: const Color(0xFFFEF2F2),
        borderColor: const Color(0xFFFCA5A5),
        icon: Icons.person_search_outlined,
        iconColor: const Color(0xFFB91C1C),
        title: 'Empleado no encontrado',
        titleColor: const Color(0xFF991B1B),
        child: Text(
          'No se encontró ningún empleado registrado para "$criterio". '
          'Verifique la cédula e intente nuevamente.',
          style: const TextStyle(color: Color(0xFF7F1D1D)),
        ),
      ),
      EmpleadoInactivo(:final empleado) => _BannerContainer(
        backgroundColor: const Color(0xFFFEF2F2),
        borderColor: const Color(0xFFFCA5A5),
        icon: Icons.block_outlined,
        iconColor: const Color(0xFFB91C1C),
        title: 'Empleado inactivo',
        titleColor: const Color(0xFF991B1B),
        child: Text(
          '${empleado.nombre} (${empleado.cedula}) está marcado como INACTIVO '
          'y no puede registrar llegada.',
          style: const TextStyle(color: Color(0xFF7F1D1D)),
        ),
      ),
      EntradaInvalida(:final mensaje) => _BannerContainer(
        backgroundColor: const Color(0xFFFEF2F2),
        borderColor: const Color(0xFFFCA5A5),
        icon: Icons.info_outline,
        iconColor: const Color(0xFFB91C1C),
        title: 'Dato inválido',
        titleColor: const Color(0xFF991B1B),
        child: Text(
          mensaje,
          style: const TextStyle(color: Color(0xFF7F1D1D)),
        ),
      ),
    };
  }

  String _labelMetodo(MetodoRegistro metodo) {
    return switch (metodo) {
      MetodoRegistro.escaner => 'Escáner',
      MetodoRegistro.cedula => 'Cédula completa',
      MetodoRegistro.ultimos4 => 'Últimos 4 dígitos',
    };
  }
}

class _BannerContainer extends StatelessWidget {
  const _BannerContainer({
    required this.backgroundColor,
    required this.borderColor,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.titleColor,
    required this.child,
  });

  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;
  final Color iconColor;
  final String title;
  final Color titleColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 6),
                child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

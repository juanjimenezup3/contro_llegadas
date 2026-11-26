import 'package:flutter/material.dart';

import '../../domain/use_cases/verificar_base_datos_use_case.dart';

/// Tarjeta reutilizable que muestra el estado actual de la base de datos SQLite local.
class DatabaseStatusCard extends StatelessWidget {
  const DatabaseStatusCard({
    super.key,
    required this.cargando,
    required this.estado,
  });

  final bool cargando;
  final EstadoBaseDatos? estado;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Base de datos local:',
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 12),
            if (cargando)
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('Verificando conexión...'),
                ],
              )
            else if (estado != null && estado!.listaParaUsar)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '✓ Conectada',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Empleados registrados: ${estado!.totalEmpleados}',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  if (estado!.ruta.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      estado!.ruta,
                      style: textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Error de conexión',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFB91C1C),
                    ),
                  ),
                  if (estado?.mensajeError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      estado!.mensajeError!,
                      style: textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF991B1B),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

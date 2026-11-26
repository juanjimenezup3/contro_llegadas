import 'empleado.dart';
import 'llegada.dart';

/// Proyección combinada de una llegada junto con los datos del empleado asociado.
class LlegadaDetalle {
  const LlegadaDetalle({
    required this.llegada,
    required this.empleado,
  });

  final Llegada llegada;
  final Empleado empleado;
}

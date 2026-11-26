import 'empleado.dart';
import 'llegada.dart';

/// Resultado tipado del intento de registro de llegada de un empleado.
sealed class ResultadoRegistroLlegada {
  const ResultadoRegistroLlegada();
}

/// Llegada registrada correctamente en SQLite.
class RegistroExitoso extends ResultadoRegistroLlegada {
  const RegistroExitoso({
    required this.empleado,
    required this.llegada,
  });

  final Empleado empleado;
  final Llegada llegada;
}

/// El empleado ya contaba con un registro de llegada en la fecha actual.
class RegistroDuplicado extends ResultadoRegistroLlegada {
  const RegistroDuplicado({
    required this.empleado,
    required this.llegadaExistente,
  });

  final Empleado empleado;
  final Llegada llegadaExistente;
}

/// Más de un empleado coincide con los últimos cuatro dígitos ingresados.
class MultiplesCoincidencias extends ResultadoRegistroLlegada {
  const MultiplesCoincidencias({
    required this.criterio,
    required this.candidatos,
  });

  final String criterio;
  final List<Empleado> candidatos;
}

/// No se encontró ningún empleado para la cédula o últimos cuatro dígitos.
class EmpleadoNoEncontrado extends ResultadoRegistroLlegada {
  const EmpleadoNoEncontrado({required this.criterio});

  final String criterio;
}

/// El empleado existe, pero se encuentra marcado como inactivo.
class EmpleadoInactivo extends ResultadoRegistroLlegada {
  const EmpleadoInactivo({required this.empleado});

  final Empleado empleado;
}

/// La entrada proporcionada no cumple el formato mínimo requerido.
class EntradaInvalida extends ResultadoRegistroLlegada {
  const EntradaInvalida({required this.mensaje});

  final String mensaje;
}

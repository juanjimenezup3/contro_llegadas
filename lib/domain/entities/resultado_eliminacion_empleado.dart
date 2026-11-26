/// Resultado de intentar eliminar un empleado registrado en SQLite.
sealed class ResultadoEliminacionEmpleado {
  const ResultadoEliminacionEmpleado();
}

/// El empleado no tenía llegadas asociadas y fue eliminado permanentemente.
class EliminacionExitosa extends ResultadoEliminacionEmpleado {
  const EliminacionExitosa();
}

/// El empleado tiene llegadas históricas asociadas y no puede eliminarse.
class EliminacionBloqueadaPorHistorial extends ResultadoEliminacionEmpleado {
  const EliminacionBloqueadaPorHistorial({required this.totalLlegadas});

  final int totalLlegadas;
}

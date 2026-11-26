/// Estado laboral de un empleado dentro del sistema local.
enum EstadoEmpleado {
  activo('ACTIVO'),
  inactivo('INACTIVO');

  const EstadoEmpleado(this.codigo);

  /// Código almacenado en SQLite.
  final String codigo;

  /// Resuelve un [EstadoEmpleado] a partir de su código persistido.
  static EstadoEmpleado fromCodigo(String codigo) {
    final normalized = codigo.trim().toUpperCase();
    for (final estado in EstadoEmpleado.values) {
      if (estado.codigo == normalized) {
        return estado;
      }
    }
    throw ArgumentError.value(
      codigo,
      'codigo',
      'Estado de empleado no soportado',
    );
  }
}

/// Entidad principal que representa a un empleado registrado en el sistema.
class Empleado {
  const Empleado({
    this.id,
    required this.cedula,
    required this.nombre,
    this.puestoTrabajo,
    this.estado = EstadoEmpleado.activo,
  });

  final int? id;
  final String cedula;
  final String nombre;
  final String? puestoTrabajo;
  final EstadoEmpleado estado;

  Empleado copyWith({
    int? id,
    String? cedula,
    String? nombre,
    String? puestoTrabajo,
    EstadoEmpleado? estado,
  }) {
    return Empleado(
      id: id ?? this.id,
      cedula: cedula ?? this.cedula,
      nombre: nombre ?? this.nombre,
      puestoTrabajo: puestoTrabajo ?? this.puestoTrabajo,
      estado: estado ?? this.estado,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Empleado &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          cedula == other.cedula &&
          nombre == other.nombre &&
          puestoTrabajo == other.puestoTrabajo &&
          estado == other.estado;

  @override
  int get hashCode => Object.hash(id, cedula, nombre, puestoTrabajo, estado);
}

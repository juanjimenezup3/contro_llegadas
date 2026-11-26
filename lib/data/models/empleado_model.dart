import '../../core/constants/database_constants.dart';
import '../../domain/entities/empleado.dart';

/// Modelo de transferencia entre SQLite y la entidad de dominio [Empleado].
class EmpleadoModel {
  const EmpleadoModel({
    this.id,
    required this.cedula,
    required this.nombre,
    this.puestoTrabajo,
    required this.estado,
  });

  factory EmpleadoModel.fromMap(Map<String, Object?> map) {
    return EmpleadoModel(
      id: map[DatabaseConstants.colId] as int?,
      cedula: map[DatabaseConstants.colCedula] as String,
      nombre: map[DatabaseConstants.colNombre] as String,
      puestoTrabajo: map[DatabaseConstants.colPuestoTrabajo] as String?,
      estado: map[DatabaseConstants.colEstado] as String,
    );
  }

  factory EmpleadoModel.fromEntity(Empleado entity) {
    return EmpleadoModel(
      id: entity.id,
      cedula: entity.cedula,
      nombre: entity.nombre,
      puestoTrabajo: entity.puestoTrabajo,
      estado: entity.estado.codigo,
    );
  }

  final int? id;
  final String cedula;
  final String nombre;
  final String? puestoTrabajo;
  final String estado;

  Map<String, Object?> toMap() {
    return {
      if (id != null) DatabaseConstants.colId: id,
      DatabaseConstants.colCedula: cedula,
      DatabaseConstants.colNombre: nombre,
      DatabaseConstants.colPuestoTrabajo: puestoTrabajo,
      DatabaseConstants.colEstado: estado,
    };
  }

  Empleado toEntity() {
    return Empleado(
      id: id,
      cedula: cedula,
      nombre: nombre,
      puestoTrabajo: puestoTrabajo,
      estado: EstadoEmpleado.fromCodigo(estado),
    );
  }
}

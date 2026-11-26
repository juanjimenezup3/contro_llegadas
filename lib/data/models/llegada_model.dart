import '../../core/constants/database_constants.dart';
import '../../domain/entities/llegada.dart';
import '../../domain/entities/metodo_registro.dart';

/// Modelo de transferencia entre SQLite y la entidad de dominio [Llegada].
class LlegadaModel {
  const LlegadaModel({
    this.id,
    required this.empleadoId,
    required this.fecha,
    required this.hora,
    required this.fechaHora,
    required this.metodo,
  });

  factory LlegadaModel.fromMap(Map<String, Object?> map) {
    return LlegadaModel(
      id: map[DatabaseConstants.colId] as int?,
      empleadoId: map[DatabaseConstants.colEmpleadoId] as int,
      fecha: map[DatabaseConstants.colFecha] as String,
      hora: map[DatabaseConstants.colHora] as String,
      fechaHora: map[DatabaseConstants.colFechaHora] as String,
      metodo: map[DatabaseConstants.colMetodo] as String,
    );
  }

  factory LlegadaModel.fromEntity(Llegada entity) {
    return LlegadaModel(
      id: entity.id,
      empleadoId: entity.empleadoId,
      fecha: entity.fecha,
      hora: entity.hora,
      fechaHora: entity.fechaHora,
      metodo: entity.metodo.codigo,
    );
  }

  final int? id;
  final int empleadoId;
  final String fecha;
  final String hora;
  final String fechaHora;
  final String metodo;

  Map<String, Object?> toMap() {
    return {
      if (id != null) DatabaseConstants.colId: id,
      DatabaseConstants.colEmpleadoId: empleadoId,
      DatabaseConstants.colFecha: fecha,
      DatabaseConstants.colHora: hora,
      DatabaseConstants.colFechaHora: fechaHora,
      DatabaseConstants.colMetodo: metodo,
    };
  }

  Llegada toEntity() {
    return Llegada(
      id: id,
      empleadoId: empleadoId,
      fecha: fecha,
      hora: hora,
      fechaHora: fechaHora,
      metodo: MetodoRegistro.fromCodigo(metodo),
    );
  }
}

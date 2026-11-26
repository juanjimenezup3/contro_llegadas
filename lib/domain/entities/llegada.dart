import 'metodo_registro.dart';

/// Entidad principal que representa el registro de llegada de un empleado.
class Llegada {
  const Llegada({
    this.id,
    required this.empleadoId,
    required this.fecha,
    required this.hora,
    required this.fechaHora,
    required this.metodo,
  });

  final int? id;
  final int empleadoId;
  final String fecha;
  final String hora;
  final String fechaHora;
  final MetodoRegistro metodo;

  Llegada copyWith({
    int? id,
    int? empleadoId,
    String? fecha,
    String? hora,
    String? fechaHora,
    MetodoRegistro? metodo,
  }) {
    return Llegada(
      id: id ?? this.id,
      empleadoId: empleadoId ?? this.empleadoId,
      fecha: fecha ?? this.fecha,
      hora: hora ?? this.hora,
      fechaHora: fechaHora ?? this.fechaHora,
      metodo: metodo ?? this.metodo,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Llegada &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          empleadoId == other.empleadoId &&
          fecha == other.fecha &&
          hora == other.hora &&
          fechaHora == other.fechaHora &&
          metodo == other.metodo;

  @override
  int get hashCode =>
      Object.hash(id, empleadoId, fecha, hora, fechaHora, metodo);
}

/// Constantes de esquema y configuración de la base de datos SQLite local.
abstract final class DatabaseConstants {
  static const String databaseFileName = 'control_llegadas.db';
  static const int databaseVersion = 2;

  // Tabla de empleados
  static const String tableEmpleados = 'empleados';
  static const String colId = 'id';
  static const String colCedula = 'cedula';
  static const String colNombre = 'nombre';
  static const String colPuestoTrabajo = 'puesto_trabajo';
  static const String colEstado = 'estado';

  // Tabla de llegadas
  static const String tableLlegadas = 'llegadas';
  static const String colEmpleadoId = 'empleado_id';
  static const String colFecha = 'fecha';
  static const String colHora = 'hora';
  static const String colFechaHora = 'fecha_hora';
  static const String colMetodo = 'metodo';

  // Índices
  static const String idxLlegadasEmpleadoFecha = 'idx_llegadas_empleado_fecha';
  static const String idxLlegadasFecha = 'idx_llegadas_fecha';
}

/// Métodos soportados para identificar a un empleado al registrar su llegada.
enum MetodoRegistro {
  escaner('ESCANER'),
  cedula('CEDULA'),
  ultimos4('ULTIMOS_4');

  const MetodoRegistro(this.codigo);

  /// Código almacenado en SQLite.
  final String codigo;

  /// Resuelve un [MetodoRegistro] a partir de su código persistido en SQLite.
  static MetodoRegistro fromCodigo(String codigo) {
    final normalized = codigo.trim().toUpperCase();
    for (final metodo in MetodoRegistro.values) {
      if (metodo.codigo == normalized) {
        return metodo;
      }
    }
    throw ArgumentError.value(
      codigo,
      'codigo',
      'Método de registro no soportado',
    );
  }
}

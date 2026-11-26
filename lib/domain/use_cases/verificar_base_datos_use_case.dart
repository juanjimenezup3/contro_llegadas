import '../../core/database/app_database.dart';
import '../repositories/empleado_repository.dart';
import '../repositories/llegada_repository.dart';

/// Resultado del diagnóstico inicial de la base de datos local SQLite.
class EstadoBaseDatos {
  const EstadoBaseDatos({
    required this.conectada,
    required this.ruta,
    required this.tablasPreparadas,
    required this.totalEmpleados,
    required this.totalLlegadas,
    this.mensajeError,
  });

  final bool conectada;
  final String ruta;
  final bool tablasPreparadas;
  final int totalEmpleados;
  final int totalLlegadas;
  final String? mensajeError;

  bool get listaParaUsar => conectada && tablasPreparadas;
}

/// Caso de uso que inicializa y verifica la salud de la base de datos SQLite local.
class VerificarBaseDatosUseCase {
  const VerificarBaseDatosUseCase({
    required AppDatabase appDatabase,
    required EmpleadoRepository empleadoRepository,
    required LlegadaRepository llegadaRepository,
  })  : _appDatabase = appDatabase,
        _empleadoRepository = empleadoRepository,
        _llegadaRepository = llegadaRepository;

  final AppDatabase _appDatabase;
  final EmpleadoRepository _empleadoRepository;
  final LlegadaRepository _llegadaRepository;

  /// Abre la base de datos, verifica sus tablas y consulta conteos sin crear datos ficticios.
  Future<EstadoBaseDatos> call() async {
    String ruta = '';
    try {
      ruta = await _appDatabase.getDatabasePath();
      final db = await _appDatabase.database;
      final tablasPreparadas = await _appDatabase.hasRequiredTables();
      final totalEmpleados =
          tablasPreparadas ? await _empleadoRepository.contar() : 0;
      final totalLlegadas =
          tablasPreparadas ? await _llegadaRepository.contar() : 0;

      return EstadoBaseDatos(
        conectada: db.isOpen,
        ruta: ruta,
        tablasPreparadas: tablasPreparadas,
        totalEmpleados: totalEmpleados,
        totalLlegadas: totalLlegadas,
        mensajeError: tablasPreparadas
            ? null
            : 'Las tablas requeridas no se encuentran en SQLite.',
      );
    } catch (error) {
      return EstadoBaseDatos(
        conectada: false,
        ruta: ruta,
        tablasPreparadas: false,
        totalEmpleados: 0,
        totalLlegadas: 0,
        mensajeError: error.toString(),
      );
    }
  }
}

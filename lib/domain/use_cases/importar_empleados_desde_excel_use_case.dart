import '../../data/datasources/local/prove_excel_reader.dart';
import '../entities/resultado_importacion.dart';
import '../repositories/empleado_repository.dart';

/// Caso de uso para importar empleados desde `PROVE.xlsx` hacia SQLite local.
class ImportarEmpleadosDesdeExcelUseCase {
  const ImportarEmpleadosDesdeExcelUseCase({
    required ProveExcelReader excelReader,
    required EmpleadoRepository empleadoRepository,
  })  : _excelReader = excelReader,
        _empleadoRepository = empleadoRepository;

  final ProveExcelReader _excelReader;
  final EmpleadoRepository _empleadoRepository;

  /// Lee los empleados desde [rutaArchivo] y los importa de forma idempotente.
  Future<ResultadoImportacion> call(String rutaArchivo) async {
    final empleados = await _excelReader.leerDesdeArchivo(rutaArchivo);
    return _empleadoRepository.importarLote(
      empleados,
      rutaArchivo: rutaArchivo,
    );
  }
}

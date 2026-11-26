import 'dart:io';

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/prove_excel_reader.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/domain/use_cases/importar_empleados_desde_excel_use_case.dart';

/// Herramienta CLI para importar los empleados iniciales desde `PROVE.xlsx` a SQLite.
///
/// Uso:
/// `dart run tool/importar_empleados.dart "c:\ruta\PROVE.xlsx"`
Future<void> main(List<String> args) async {
  final excelPath = args.isNotEmpty
      ? args.first
      : r'c:\Users\juanf\Downloads\PROVE.xlsx';

  final pathProvider = DatabasePathProvider();
  final appDatabase = AppDatabase(pathProvider: pathProvider);
  final empleadoDatasource = EmpleadoLocalDatasource(appDatabase);
  final empleadoRepository = EmpleadoRepositoryImpl(empleadoDatasource);
  final useCase = ImportarEmpleadosDesdeExcelUseCase(
    excelReader: const ProveExcelReader(),
    empleadoRepository: empleadoRepository,
  );

  try {
    final dbPath = await appDatabase.getDatabasePath();
    final resultado = await useCase(excelPath);
    final totalEnSqlite = await empleadoRepository.contar();

    stdout.writeln('Importación completada');
    stdout.writeln('Archivo origen : ${resultado.rutaArchivo}');
    stdout.writeln('Base de datos  : $dbPath');
    stdout.writeln('Leídos         : ${resultado.totalLeidos}');
    stdout.writeln('Insertados     : ${resultado.insertados}');
    stdout.writeln('Actualizados   : ${resultado.actualizados}');
    stdout.writeln('Sin cambios    : ${resultado.sinCambios}');
    stdout.writeln('Total en SQLite: $totalEnSqlite');
  } catch (error) {
    stderr.writeln('Error en importación: $error');
    exitCode = 1;
  } finally {
    await appDatabase.close();
  }
}

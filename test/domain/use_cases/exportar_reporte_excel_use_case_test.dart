import 'dart:io';

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/reporte_excel_exporter.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/use_cases/exportar_reporte_excel_use_case.dart';
import 'package:control_llegadas/domain/use_cases/obtener_llegadas_use_case.dart';
import 'package:control_llegadas/domain/use_cases/registrar_llegada_use_case.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('ExportarReporteExcelUseCase', () {
    late Directory tempDir;
    late AppDatabase appDatabase;
    late EmpleadoRepositoryImpl empleadoRepo;
    late LlegadaRepositoryImpl llegadaRepo;
    late RegistrarLlegadaUseCase registrarUseCase;
    late ExportarReporteExcelUseCase exportarUseCase;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('reporte_excel_test_');
      appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      empleadoRepo = EmpleadoRepositoryImpl(
        EmpleadoLocalDatasource(appDatabase),
      );
      llegadaRepo = LlegadaRepositoryImpl(
        LlegadaLocalDatasource(appDatabase),
      );
      final fixedNow = DateTime(2026, 11, 25, 7, 15, 0);
      registrarUseCase = RegistrarLlegadaUseCase(
        empleadoRepository: empleadoRepo,
        llegadaRepository: llegadaRepo,
        nowProvider: () => fixedNow,
      );
      exportarUseCase = ExportarReporteExcelUseCase(
        obtenerLlegadasUseCase: ObtenerLlegadasUseCase(
          llegadaRepository: llegadaRepo,
          nowProvider: () => fixedNow,
        ),
        empleadoRepository: empleadoRepo,
        nowProvider: () => fixedNow,
      );

      await empleadoRepo.importarLote(const [
        Empleado(
          cedula: '43710337',
          nombre: 'ALVAREZ ALVAREZ MARTHA ELENA',
          puestoTrabajo: 'TAQUILLEROS',
        ),
        Empleado(
          cedula: '1035865406',
          nombre: 'ARENAS SILVA ASTRID JANETH',
          puestoTrabajo: 'TAQUILLEROS',
        ),
      ]);
      await registrarUseCase.registrarPorEntrada('43710337');
    });

    tearDown(() async {
      await appDatabase.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('genera archivo .xlsx con hojas Llegadas y Resumen y pendientes del día', () async {
      final outputPath = p.join(tempDir.path, 'reporte_2026-11-25.xlsx');

      final resultado = await exportarUseCase.exportar(
        rutaDestino: outputPath,
        fecha: '2026-11-25',
      );

      expect(resultado.totalRegistros, equals(1));
      expect(resultado.totalPendientes, equals(1));
      expect(await File(outputPath).exists(), isTrue);

      final bytes = await File(outputPath).readAsBytes();
      final decoded = Excel.decodeBytes(bytes);

      expect(
        decoded.tables.keys,
        containsAll([
          ReporteExcelExporter.sheetLlegadas,
          ReporteExcelExporter.sheetResumen,
        ]),
      );
      expect(decoded.tables.keys, isNot(contains('Sheet1')));

      final llegadasRows = decoded.tables[ReporteExcelExporter.sheetLlegadas]!.rows;
      expect(llegadasRows.length, equals(4));
      expect(llegadasRows[3][3]?.value.toString(), equals('43710337'));
      expect(
        llegadasRows[3][4]?.value.toString(),
        equals('ALVAREZ ALVAREZ MARTHA ELENA'),
      );

      final resumenRows = decoded.tables[ReporteExcelExporter.sheetResumen]!.rows;
      final contienePendiente = resumenRows.any(
        (row) => row.any((cell) => cell?.value.toString() == '1035865406'),
      );
      expect(contienePendiente, isTrue);
    });
  });
}

import 'dart:io';

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/prove_excel_reader.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/domain/use_cases/importar_empleados_desde_excel_use_case.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('ProveExcelReader e ImportarEmpleadosDesdeExcelUseCase', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('prove_excel_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    List<int> buildSampleProveWorkbook() {
      final excel = Excel.createExcel();
      final defaultSheet = excel.getDefaultSheet()!;
      excel.rename(defaultSheet, 'PERSONAL FIJO');
      final sheet = excel['PERSONAL FIJO'];

      sheet.appendRow([TextCellValue('MATRIZ ZONA BELEN PROVEEDURIA')]);
      sheet.appendRow([
        TextCellValue('PUESTO DE TRABAJO'),
        TextCellValue('ITEM '),
        TextCellValue('NOMBRE'),
        TextCellValue('CEDULA'),
      ]);
      sheet.appendRow([
        TextCellValue('TAQUILLEROS'),
        IntCellValue(1),
        TextCellValue('  ALVAREZ ALVAREZ  MARTHA ELENA '),
        IntCellValue(43710337),
      ]);
      sheet.appendRow([
        null,
        IntCellValue(2),
        TextCellValue('CORDERO BETANCUR MARIANA '),
        IntCellValue(98625573),
      ]);
      sheet.appendRow([
        TextCellValue('OPERARIO DE ASISTENCIA  COMERCIAL'),
        IntCellValue(3),
        TextCellValue('TORDECILLA  DUEÑAS ALBA CELESTINA'),
        IntCellValue(1055573),
      ]);

      return excel.encode()!;
    }

    test('lee estructura agrupada de PROVE y normaliza espacios', () {
      const reader = ProveExcelReader();
      final empleados = reader.leerDesdeBytes(buildSampleProveWorkbook());

      expect(empleados.length, equals(3));
      expect(empleados[0].nombre, equals('ALVAREZ ALVAREZ MARTHA ELENA'));
      expect(empleados[0].cedula, equals('43710337'));
      expect(empleados[0].puestoTrabajo, equals('TAQUILLEROS'));

      expect(empleados[1].nombre, equals('CORDERO BETANCUR MARIANA'));
      expect(empleados[1].puestoTrabajo, equals('TAQUILLEROS'));

      expect(empleados[2].nombre, equals('TORDECILLA DUEÑAS ALBA CELESTINA'));
      expect(
        empleados[2].puestoTrabajo,
        equals('OPERARIO DE ASISTENCIA COMERCIAL'),
      );
    });

    test('importa de forma idempotente y encuentra colisiones por últimos 4 dígitos', () async {
      final excelPath = p.join(tempDir.path, 'PROVE_TEST.xlsx');
      await File(excelPath).writeAsBytes(buildSampleProveWorkbook());

      final appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      final repository = EmpleadoRepositoryImpl(
        EmpleadoLocalDatasource(appDatabase),
      );
      final useCase = ImportarEmpleadosDesdeExcelUseCase(
        excelReader: const ProveExcelReader(),
        empleadoRepository: repository,
      );

      final firstRun = await useCase(excelPath);
      expect(firstRun.totalLeidos, equals(3));
      expect(firstRun.insertados, equals(3));
      expect(firstRun.actualizados, equals(0));
      expect(firstRun.sinCambios, equals(0));

      final secondRun = await useCase(excelPath);
      expect(secondRun.totalLeidos, equals(3));
      expect(secondRun.insertados, equals(0));
      expect(secondRun.actualizados, equals(0));
      expect(secondRun.sinCambios, equals(3));

      final ultimos4 = await repository.buscarPorUltimos4('5573');
      expect(ultimos4.length, equals(2));

      await appDatabase.close();
    });
  });
}

import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/core/errors/app_exception.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/entities/metodo_registro.dart';
import 'package:control_llegadas/domain/use_cases/gestionar_llegadas_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('GestionarLlegadasUseCase CRUD', () {
    late AppDatabase appDatabase;
    late EmpleadoRepositoryImpl empleadoRepo;
    late LlegadaRepositoryImpl llegadaRepo;
    late GestionarLlegadasUseCase useCase;
    late int empUnoId;
    late int empDosId;

    setUp(() async {
      appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      empleadoRepo = EmpleadoRepositoryImpl(EmpleadoLocalDatasource(appDatabase));
      llegadaRepo = LlegadaRepositoryImpl(LlegadaLocalDatasource(appDatabase));
      useCase = GestionarLlegadasUseCase(
        llegadaRepository: llegadaRepo,
        empleadoRepository: empleadoRepo,
      );

      await empleadoRepo.importarLote(const [
        Empleado(
          cedula: '43710337',
          nombre: 'ALVAREZ ALVAREZ MARTHA ELENA',
          puestoTrabajo: 'TAQUILLEROS',
        ),
        Empleado(
          cedula: '98625573',
          nombre: 'PEREZ CARLOS EDUARDO',
          puestoTrabajo: 'OPERARIO',
        ),
      ]);
      empUnoId = (await empleadoRepo.buscarPorCedula('43710337'))!.id!;
      empDosId = (await empleadoRepo.buscarPorCedula('98625573'))!.id!;
    });

    tearDown(() async {
      await appDatabase.close();
    });

    test('crea llegada manual normalizando hora y bloquea duplicado en la misma fecha', () async {
      final creada = await useCase.crearManual(
        empleadoId: empUnoId,
        fecha: '2026-11-25',
        hora: '07:05',
        metodo: MetodoRegistro.cedula,
      );

      expect(creada.id, isNotNull);
      expect(creada.hora, equals('07:05:00'));
      expect(creada.fechaHora, equals('2026-11-25 07:05:00'));
      expect(await llegadaRepo.contar(), equals(1));

      await expectLater(
        useCase.crearManual(
          empleadoId: empUnoId,
          fecha: '2026-11-25',
          hora: '08:00:00',
          metodo: MetodoRegistro.ultimos4,
        ),
        throwsA(isA<AppValidationException>()),
      );
    });

    test('actualiza hora, método y empleado validando unicidad diaria', () async {
      final llegadaUno = await useCase.crearManual(
        empleadoId: empUnoId,
        fecha: '2026-11-25',
        hora: '07:00:00',
        metodo: MetodoRegistro.escaner,
      );
      await useCase.crearManual(
        empleadoId: empDosId,
        fecha: '2026-11-25',
        hora: '07:10:00',
        metodo: MetodoRegistro.cedula,
      );

      final actualizada = await useCase.actualizar(
        llegadaId: llegadaUno.id!,
        empleadoId: empUnoId,
        fecha: '2026-11-25',
        hora: '07:45',
        metodo: MetodoRegistro.ultimos4,
      );
      expect(actualizada.hora, equals('07:45:00'));
      expect(actualizada.metodo, equals(MetodoRegistro.ultimos4));

      await expectLater(
        useCase.actualizar(
          llegadaId: llegadaUno.id!,
          empleadoId: empDosId,
          fecha: '2026-11-25',
          hora: '09:00:00',
          metodo: MetodoRegistro.cedula,
        ),
        throwsA(isA<AppValidationException>()),
      );
    });

    test('rechaza fechas u horas inválidas y permite eliminar llegada', () async {
      await expectLater(
        useCase.crearManual(
          empleadoId: empUnoId,
          fecha: '2026-02-30',
          hora: '07:00:00',
          metodo: MetodoRegistro.cedula,
        ),
        throwsA(isA<AppValidationException>()),
      );

      await expectLater(
        useCase.crearManual(
          empleadoId: empUnoId,
          fecha: '2026-11-25',
          hora: '25:99',
          metodo: MetodoRegistro.cedula,
        ),
        throwsA(isA<AppValidationException>()),
      );

      final creada = await useCase.crearManual(
        empleadoId: empUnoId,
        fecha: '2026-11-25',
        hora: '06:50:00',
        metodo: MetodoRegistro.escaner,
      );
      expect(await llegadaRepo.contar(), equals(1));

      await useCase.eliminar(creada.id!);
      expect(await llegadaRepo.contar(), equals(0));

      final recreada = await useCase.crearManual(
        empleadoId: empUnoId,
        fecha: '2026-11-25',
        hora: '07:15:00',
        metodo: MetodoRegistro.cedula,
      );
      expect(recreada.id, isNotNull);
    });
  });
}

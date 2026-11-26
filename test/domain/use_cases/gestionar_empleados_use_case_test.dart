import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/core/errors/app_exception.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/entities/resultado_eliminacion_empleado.dart';
import 'package:control_llegadas/domain/use_cases/gestionar_empleados_use_case.dart';
import 'package:control_llegadas/domain/use_cases/registrar_llegada_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('GestionarEmpleadosUseCase CRUD', () {
    late AppDatabase appDatabase;
    late EmpleadoRepositoryImpl empleadoRepo;
    late LlegadaRepositoryImpl llegadaRepo;
    late GestionarEmpleadosUseCase useCase;

    setUp(() {
      appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      empleadoRepo = EmpleadoRepositoryImpl(
        EmpleadoLocalDatasource(appDatabase),
      );
      llegadaRepo = LlegadaRepositoryImpl(
        LlegadaLocalDatasource(appDatabase),
      );
      useCase = GestionarEmpleadosUseCase(empleadoRepository: empleadoRepo);
    });

    tearDown(() async {
      await appDatabase.close();
    });

    test('crea, normaliza, actualiza y valida unicidad de cédula', () async {
      final creado = await useCase.crear(
        cedula: '1.099.112.233',
        nombre: '  perez   gomez carlos ',
        puestoTrabajo: '  taquilleros  ',
      );

      expect(creado.id, isNotNull);
      expect(creado.cedula, equals('1099112233'));
      expect(creado.nombre, equals('PEREZ GOMEZ CARLOS'));
      expect(creado.puestoTrabajo, equals('TAQUILLEROS'));
      expect(creado.estado, equals(EstadoEmpleado.activo));

      expect(
        () => useCase.crear(
          cedula: '1099112233',
          nombre: 'OTRO EMPLEADO',
        ),
        throwsA(isA<AppException>()),
      );

      final otro = await useCase.crear(
        cedula: '43710337',
        nombre: 'MARTHA ALVAREZ',
        puestoTrabajo: 'OPERARIO',
      );

      expect(
        () => useCase.actualizar(
          original: otro,
          cedula: '1099112233',
          nombre: 'MARTHA ALVAREZ',
          puestoTrabajo: 'OPERARIO',
          estado: EstadoEmpleado.activo,
        ),
        throwsA(isA<AppException>()),
      );

      final actualizado = await useCase.actualizar(
        original: creado,
        cedula: '1099112233',
        nombre: 'PEREZ GOMEZ CARLOS ANDRES',
        puestoTrabajo: '',
        estado: EstadoEmpleado.inactivo,
      );

      expect(actualizado.id, equals(creado.id));
      expect(actualizado.nombre, equals('PEREZ GOMEZ CARLOS ANDRES'));
      expect(actualizado.puestoTrabajo, isNull);
      expect(actualizado.estado, equals(EstadoEmpleado.inactivo));

      final puestos = await useCase.obtenerPuestosDisponibles();
      expect(puestos, equals(['OPERARIO']));
    });

    test('elimina empleado sin llegadas y bloquea eliminación cuando tiene historial', () async {
      final sinLlegadas = await useCase.crear(
        cedula: '1099112233',
        nombre: 'SIN HISTORIAL',
      );
      final conLlegada = await useCase.crear(
        cedula: '1152693344',
        nombre: 'CON HISTORIAL',
      );

      final registrarUseCase = RegistrarLlegadaUseCase(
        empleadoRepository: empleadoRepo,
        llegadaRepository: llegadaRepo,
        nowProvider: () => DateTime(2026, 11, 25, 7, 30, 0),
      );
      await registrarUseCase.registrarPorEntrada('1152693344');

      final resOk = await useCase.eliminar(sinLlegadas);
      expect(resOk, isA<EliminacionExitosa>());
      expect(await empleadoRepo.contar(), equals(1));

      final resBloqueado = await useCase.eliminar(conLlegada);
      expect(resBloqueado, isA<EliminacionBloqueadaPorHistorial>());
      expect(
        (resBloqueado as EliminacionBloqueadaPorHistorial).totalLlegadas,
        equals(1),
      );
      expect(await empleadoRepo.contar(), equals(1));
    });
  });
}

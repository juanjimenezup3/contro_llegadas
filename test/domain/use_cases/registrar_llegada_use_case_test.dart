import 'package:control_llegadas/core/database/app_database.dart';
import 'package:control_llegadas/core/database/database_path_provider.dart';
import 'package:control_llegadas/data/datasources/local/empleado_local_datasource.dart';
import 'package:control_llegadas/data/datasources/local/llegada_local_datasource.dart';
import 'package:control_llegadas/data/repositories/empleado_repository_impl.dart';
import 'package:control_llegadas/data/repositories/llegada_repository_impl.dart';
import 'package:control_llegadas/domain/entities/empleado.dart';
import 'package:control_llegadas/domain/entities/metodo_registro.dart';
import 'package:control_llegadas/domain/entities/resultado_registro_llegada.dart';
import 'package:control_llegadas/domain/use_cases/gestionar_empleados_use_case.dart';
import 'package:control_llegadas/domain/use_cases/obtener_llegadas_use_case.dart';
import 'package:control_llegadas/domain/use_cases/registrar_llegada_use_case.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  group('Casos de uso de llegadas y empleados', () {
    late AppDatabase appDatabase;
    late EmpleadoRepositoryImpl empleadoRepo;
    late LlegadaRepositoryImpl llegadaRepo;
    late RegistrarLlegadaUseCase registrarUseCase;
    late ObtenerLlegadasUseCase obtenerUseCase;
    late GestionarEmpleadosUseCase gestionarEmpleadosUseCase;
    late DateTime currentTime;

    setUp(() async {
      currentTime = DateTime(2026, 11, 25, 7, 3, 21);
      appDatabase = AppDatabase(
        pathProvider: DatabasePathProvider(customPath: inMemoryDatabasePath),
      );
      empleadoRepo = EmpleadoRepositoryImpl(
        EmpleadoLocalDatasource(appDatabase),
      );
      llegadaRepo = LlegadaRepositoryImpl(
        LlegadaLocalDatasource(appDatabase),
      );
      registrarUseCase = RegistrarLlegadaUseCase(
        empleadoRepository: empleadoRepo,
        llegadaRepository: llegadaRepo,
        nowProvider: () => currentTime,
      );
      obtenerUseCase = ObtenerLlegadasUseCase(
        llegadaRepository: llegadaRepo,
        nowProvider: () => currentTime,
      );
      gestionarEmpleadosUseCase = GestionarEmpleadosUseCase(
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
          nombre: 'EMPLEADO UNO COLISION',
          puestoTrabajo: 'OPERARIO',
        ),
        Empleado(
          cedula: '1055573',
          nombre: 'EMPLEADO DOS COLISION',
          puestoTrabajo: 'OPERARIO',
        ),
        Empleado(
          cedula: '99998888',
          nombre: 'EMPLEADO INACTIVO TEST',
          puestoTrabajo: 'TAQUILLEROS',
          estado: EstadoEmpleado.inactivo,
        ),
      ]);
    });

    tearDown(() async {
      await appDatabase.close();
    });

    test('registra por cédula completa y controla duplicado del mismo día', () async {
      final primero = await registrarUseCase.registrarPorEntrada('43710337');
      expect(primero, isA<RegistroExitoso>());
      final exito = primero as RegistroExitoso;
      expect(exito.llegada.metodo, equals(MetodoRegistro.cedula));
      expect(exito.llegada.fecha, equals('2026-11-25'));
      expect(exito.llegada.hora, equals('07:03:21'));

      currentTime = DateTime(2026, 11, 25, 8, 10, 0);
      final segundo = await registrarUseCase.registrarPorEntrada('43710337');
      expect(segundo, isA<RegistroDuplicado>());
      final duplicado = segundo as RegistroDuplicado;
      expect(duplicado.llegadaExistente.hora, equals('07:03:21'));
      expect(await llegadaRepo.contar(), equals(1));
    });

    test('registra por últimos 4 dígitos cuando hay coincidencia única', () async {
      final resultado = await registrarUseCase.registrarPorEntrada('0337');
      expect(resultado, isA<RegistroExitoso>());
      final exito = resultado as RegistroExitoso;
      expect(exito.empleado.cedula, equals('43710337'));
      expect(exito.llegada.metodo, equals(MetodoRegistro.ultimos4));
    });

    test('no registra automáticamente ante colisión en últimos 4 dígitos y permite selección manual', () async {
      final resultado = await registrarUseCase.registrarPorEntrada('5573');
      expect(resultado, isA<MultiplesCoincidencias>());
      final colision = resultado as MultiplesCoincidencias;
      expect(colision.candidatos.length, equals(2));
      expect(await llegadaRepo.contar(), equals(0));

      final confirmado = await registrarUseCase.registrarParaEmpleado(
        colision.candidatos.first,
        MetodoRegistro.ultimos4,
      );
      expect(confirmado, isA<RegistroExitoso>());
      expect(await llegadaRepo.contar(), equals(1));
    });

    test('rechaza entradas inválidas, inexistentes y empleados inactivos', () async {
      expect(
        await registrarUseCase.registrarPorEntrada(''),
        isA<EntradaInvalida>(),
      );
      expect(
        await registrarUseCase.registrarPorEntrada('123'),
        isA<EntradaInvalida>(),
      );
      expect(
        await registrarUseCase.registrarPorEntrada('12ab'),
        isA<EntradaInvalida>(),
      );
      expect(
        await registrarUseCase.registrarPorEntrada('0000'),
        isA<EmpleadoNoEncontrado>(),
      );
      expect(
        await registrarUseCase.registrarPorEntrada('99998888'),
        isA<EmpleadoInactivo>(),
      );
      expect(await llegadaRepo.contar(), equals(0));
    });

    test('consulta llegadas de hoy, historial filtrado y gestiona estado de empleado', () async {
      await registrarUseCase.registrarPorEntrada('43710337');
      currentTime = DateTime(2026, 11, 26, 7, 15, 0);
      await registrarUseCase.registrarPorEntrada('98625573');

      final hoy = await obtenerUseCase.obtenerHoy();
      expect(hoy.length, equals(1));
      expect(hoy.first.empleado.cedula, equals('98625573'));

      final todo = await obtenerUseCase.obtenerHistorial();
      expect(todo.length, equals(2));

      final filtrado = await obtenerUseCase.obtenerHistorial(
        filtroTexto: 'MARTHA',
      );
      expect(filtrado.length, equals(1));
      expect(filtrado.first.empleado.cedula, equals('43710337'));

      final activosAntes = await gestionarEmpleadosUseCase.listar(
        filtroEstado: EstadoEmpleado.activo,
      );
      expect(activosAntes.length, equals(3));

      await gestionarEmpleadosUseCase.cambiarEstado(
        activosAntes.first,
        EstadoEmpleado.inactivo,
      );
      final activosDespues = await gestionarEmpleadosUseCase.listar(
        filtroEstado: EstadoEmpleado.activo,
      );
      expect(activosDespues.length, equals(2));
    });

    test('registra llegada desde trama PDF417 de lector USB 2D con método ESCANER y cédula con puntos', () async {
      final lectorResultado = await registrarUseCase.registrarPorEntrada(
        'PubDSK_1 0043710337ALVAREZ ALVAREZ MARTHA 19850512 O+',
      );
      expect(lectorResultado, isA<RegistroExitoso>());
      final exitoLector = lectorResultado as RegistroExitoso;
      expect(exitoLector.empleado.cedula, equals('43710337'));
      expect(exitoLector.llegada.metodo, equals(MetodoRegistro.escaner));

      final manualConPuntos = await registrarUseCase.registrarPorEntrada(
        '98.625.573',
      );
      expect(manualConPuntos, isA<RegistroExitoso>());
      final exitoManual = manualConPuntos as RegistroExitoso;
      expect(exitoManual.empleado.cedula, equals('98625573'));
      expect(exitoManual.llegada.metodo, equals(MetodoRegistro.cedula));
    });

    test('buscarSugerencias prioriza coincidencia exacta y últimos 4 dígitos sin activar en lector', () async {
      final exacta = await registrarUseCase.buscarSugerencias('43710337');
      expect(exacta.length, equals(1));
      expect(exacta.first.nombre, equals('ALVAREZ ALVAREZ MARTHA ELENA'));

      final colision = await registrarUseCase.buscarSugerencias('5573');
      expect(colision.length, equals(2));

      expect(await registrarUseCase.buscarSugerencias('55'), isEmpty);
      expect(
        await registrarUseCase.buscarSugerencias(
          'PubDSK_1 0043710337ALVAREZ',
        ),
        isEmpty,
      );
    });
  });
}

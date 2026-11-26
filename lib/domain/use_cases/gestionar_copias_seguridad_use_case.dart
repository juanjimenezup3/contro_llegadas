import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/database/app_database.dart';
import '../../core/utils/date_time_formatter.dart';
import '../entities/copia_seguridad_info.dart';
import '../services/save_dialog_service.dart';

/// Caso de uso para generar y listar copias de seguridad locales de SQLite.
class GestionarCopiasSeguridadUseCase {
  GestionarCopiasSeguridadUseCase({
    required AppDatabase appDatabase,
    required SaveDialogService saveDialogService,
    DateTime Function()? nowProvider,
  })  : _appDatabase = appDatabase,
        _saveDialogService = saveDialogService,
        _nowProvider = nowProvider ?? DateTime.now;

  final AppDatabase _appDatabase;
  final SaveDialogService _saveDialogService;
  final DateTime Function() _nowProvider;

  /// Genera un nombre sugerido con fecha y hora para un archivo `.db`.
  String generarNombreRespaldo() {
    final ahora = _nowProvider();
    final fecha = DateTimeFormatter.formatDate(ahora);
    final hora = DateTimeFormatter.formatTime(ahora).replaceAll(':', '');
    return 'control_llegadas_backup_${fecha}_$hora.db';
  }

  /// Crea una copia automática en la carpeta predeterminada de respaldos.
  Future<CopiaSeguridadInfo> crearCopiaRapida() async {
    final carpeta = await _saveDialogService.obtenerCarpetaRespaldosPorDefecto();
    final ruta = p.join(carpeta, generarNombreRespaldo());
    return crearCopiaEnRuta(ruta);
  }

  /// Crea una copia consistente de la base de datos en [rutaDestino].
  Future<CopiaSeguridadInfo> crearCopiaEnRuta(String rutaDestino) async {
    await _appDatabase.crearCopiaSeguridad(rutaDestino);
    final file = File(rutaDestino);
    final stat = await file.stat();
    return CopiaSeguridadInfo(
      rutaArchivo: file.path,
      nombreArchivo: p.basename(file.path),
      fechaModificacion: stat.modified,
      tamanoBytes: stat.size,
    );
  }

  /// Lista las copias `.db` existentes en la carpeta predeterminada de respaldos.
  Future<List<CopiaSeguridadInfo>> listarCopiasLocales() async {
    final carpeta = await _saveDialogService.obtenerCarpetaRespaldosPorDefecto();
    final dir = Directory(carpeta);
    if (!await dir.exists()) {
      return const [];
    }

    final copias = <CopiaSeguridadInfo>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.toLowerCase().endsWith('.db')) {
        final stat = await entity.stat();
        copias.add(
          CopiaSeguridadInfo(
            rutaArchivo: entity.path,
            nombreArchivo: p.basename(entity.path),
            fechaModificacion: stat.modified,
            tamanoBytes: stat.size,
          ),
        );
      }
    }

    copias.sort(
      (a, b) => b.fechaModificacion.compareTo(a.fechaModificacion),
    );
    return copias;
  }
}

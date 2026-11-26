import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../constants/app_constants.dart';
import '../constants/database_constants.dart';
import '../errors/app_exception.dart';

/// Resuelve la ubicación persistente del archivo SQLite en Windows.
///
/// Por defecto utiliza `%LOCALAPPDATA%\ControlLlegadas\control_llegadas.db`,
/// evitando almacenar datos dentro del proyecto o en carpetas temporales.
class DatabasePathProvider {
  DatabasePathProvider({
    Map<String, String>? environment,
    String? customPath,
  })  : _environment = environment ?? Platform.environment,
        _customPath = customPath;

  final Map<String, String> _environment;
  final String? _customPath;

  /// Obtiene la ruta completa del archivo de base de datos y crea su directorio padre.
  Future<String> getDatabasePath() async {
    final customPath = _customPath;
    if (customPath != null && customPath.isNotEmpty) {
      if (customPath != inMemoryDatabasePath) {
        final parentDir = Directory(p.dirname(customPath));
        if (!await parentDir.exists()) {
          await parentDir.create(recursive: true);
        }
      }
      return customPath;
    }

    final baseDir = _resolveLocalAppDataDirectory();
    final appDirectory = Directory(
      p.join(baseDir, AppConstants.appDataFolderName),
    );
    if (!await appDirectory.exists()) {
      await appDirectory.create(recursive: true);
    }

    return p.join(appDirectory.path, DatabaseConstants.databaseFileName);
  }

  String _resolveLocalAppDataDirectory() {
    final localAppData = _environment['LOCALAPPDATA']?.trim();
    if (localAppData != null && localAppData.isNotEmpty) {
      return localAppData;
    }

    final userProfile = _environment['USERPROFILE']?.trim();
    if (userProfile != null && userProfile.isNotEmpty) {
      return p.join(userProfile, 'AppData', 'Local');
    }

    throw const AppDatabaseException(
      'No se pudo determinar la carpeta LOCALAPPDATA del usuario en Windows.',
    );
  }
}

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/constants/app_constants.dart';
import '../../../domain/entities/configuracion_camara.dart';
import '../../../domain/services/camera_config_service.dart';

/// Implementación local de [CameraConfigService] usando JSON en `%LOCALAPPDATA%\ControlLlegadas\camera_config.json`.
class LocalCameraConfigService implements CameraConfigService {
  LocalCameraConfigService({
    Map<String, String>? environment,
    String? customFilePath,
  })  : _environment = environment ?? Platform.environment,
        _customFilePath = customFilePath;

  static const String fileName = 'camera_config.json';

  final Map<String, String> _environment;
  final String? _customFilePath;

  File _resolveFile() {
    final customPath = _customFilePath;
    if (customPath != null && customPath.isNotEmpty) {
      return File(customPath);
    }

    final localAppData = _environment['LOCALAPPDATA']?.trim();
    final userProfile = _environment['USERPROFILE']?.trim();
    final baseDir = (localAppData != null && localAppData.isNotEmpty)
        ? localAppData
        : (userProfile != null && userProfile.isNotEmpty)
            ? p.join(userProfile, 'AppData', 'Local')
            : Directory.current.path;

    return File(p.join(baseDir, AppConstants.appDataFolderName, fileName));
  }

  @override
  Future<ConfiguracionCamara> cargar() async {
    try {
      final file = _resolveFile();
      if (!await file.exists()) {
        return const ConfiguracionCamara();
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return const ConfiguracionCamara();
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ConfiguracionCamara.fromJson(decoded);
      }
      if (decoded is Map) {
        return ConfiguracionCamara.fromJson(Map<String, dynamic>.from(decoded));
      }
      return const ConfiguracionCamara();
    } catch (_) {
      return const ConfiguracionCamara();
    }
  }

  @override
  Future<void> guardar(ConfiguracionCamara config) async {
    final file = _resolveFile();
    if (!await file.parent.exists()) {
      await file.parent.create(recursive: true);
    }
    await file.writeAsString(jsonEncode(config.toJson()));
  }
}

/// Implementación en memoria de [CameraConfigService] útil para pruebas sin tocar disco.
class InMemoryCameraConfigService implements CameraConfigService {
  InMemoryCameraConfigService([
    ConfiguracionCamara initial = const ConfiguracionCamara(),
  ]) : _config = initial;

  ConfiguracionCamara _config;
  int guardarCalls = 0;

  @override
  Future<ConfiguracionCamara> cargar() async => _config;

  @override
  Future<void> guardar(ConfiguracionCamara config) async {
    _config = config;
    guardarCalls++;
  }
}

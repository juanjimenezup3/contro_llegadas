import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../domain/services/barcode_service.dart';
import '../../../domain/services/ocr_service.dart';
import '../../../domain/services/save_dialog_service.dart';

/// Puente local hacia las capacidades nativas de Windows (códigos de barras, OCR y diálogos Guardar).
class WindowsNativeService
    implements OcrService, BarcodeService, SaveDialogService {
  WindowsNativeService({
    MethodChannel? channel,
    Map<String, String>? environment,
  })  : _channel = channel ?? const MethodChannel(_channelName),
        _environment = environment ?? Platform.environment;

  static const String _channelName = 'control_llegadas/native';

  final MethodChannel _channel;
  final Map<String, String> _environment;

  @override
  Future<ResultadoCodigoBarras?> decodificarImagen(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'decodeBarcodeBytes',
        {'bytes': imageBytes, 'brightness': brillo},
      );
      if (result == null) {
        return null;
      }
      final contenido = (result['payload'] as String?) ?? '';
      if (contenido.trim().isEmpty) {
        return null;
      }
      final formato = (result['format'] as String?) ?? 'PDF417';
      return ResultadoCodigoBarras(
        formato: formato,
        contenido: contenido,
      );
    } on PlatformException catch (error) {
      throw AppException(
        error.message ?? 'No fue posible decodificar el código de barras.',
        cause: error,
      );
    }
  }

  @override
  Future<String> reconocerTexto(
    Uint8List imageBytes, {
    double brillo = 0.0,
  }) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'recognizeOcrBytes',
        {'bytes': imageBytes, 'brightness': brillo},
      );
      return result ?? '';
    } on PlatformException catch (error) {
      throw AppException(
        error.message ?? 'No fue posible ejecutar el OCR local de Windows.',
        cause: error,
      );
    }
  }

  @override
  Future<String> obtenerCarpetaReportesPorDefecto() =>
      _asegurarSubcarpetaDocumentos('Reportes');

  @override
  Future<String?> seleccionarRutaGuardarExcel({
    required String defaultFileName,
    String? initialDirectory,
  }) async {
    final dir = initialDirectory ?? await obtenerCarpetaReportesPorDefecto();
    return _invocarPickSaveDialog(
      methodName: 'pickSaveExcelPath',
      defaultFileName: defaultFileName,
      initialDirectory: dir,
      errorMessage: 'No se pudo abrir el diálogo para guardar el Excel.',
    );
  }

  @override
  Future<String> obtenerCarpetaRespaldosPorDefecto() =>
      _asegurarSubcarpetaDocumentos('Respaldos');

  @override
  Future<String?> seleccionarRutaGuardarRespaldo({
    required String defaultFileName,
    String? initialDirectory,
  }) async {
    final dir = initialDirectory ?? await obtenerCarpetaRespaldosPorDefecto();
    return _invocarPickSaveDialog(
      methodName: 'pickSaveBackupPath',
      defaultFileName: defaultFileName,
      initialDirectory: dir,
      errorMessage: 'No se pudo abrir el diálogo para guardar el respaldo.',
    );
  }

  Future<String> _asegurarSubcarpetaDocumentos(String folderName) async {
    final userProfile = _environment['USERPROFILE']?.trim();
    final localAppData = _environment['LOCALAPPDATA']?.trim();

    final baseDir = (userProfile != null && userProfile.isNotEmpty)
        ? p.join(userProfile, 'Documents')
        : (localAppData != null && localAppData.isNotEmpty)
            ? localAppData
            : Directory.current.path;

    final targetDir = Directory(
      p.join(baseDir, AppConstants.appDataFolderName, folderName),
    );
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }
    return targetDir.path;
  }

  Future<String?> _invocarPickSaveDialog({
    required String methodName,
    required String defaultFileName,
    required String initialDirectory,
    required String errorMessage,
  }) async {
    try {
      return await _channel.invokeMethod<String>(
        methodName,
        <String, Object?>{
          'defaultFileName': defaultFileName,
          'initialDirectory': initialDirectory,
        },
      );
    } on PlatformException catch (error) {
      throw AppException(error.message ?? errorMessage, cause: error);
    }
  }
}

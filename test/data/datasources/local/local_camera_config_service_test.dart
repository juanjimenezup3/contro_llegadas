import 'dart:io';

import 'package:control_llegadas/data/datasources/local/local_camera_config_service.dart';
import 'package:control_llegadas/domain/entities/configuracion_camara.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('LocalCameraConfigService', () {
    test('retorna configuración predeterminada si no existe archivo y persiste cambios', () async {
      final tempDir = await Directory.systemTemp.createTemp('cam_cfg_test_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final filePath = p.join(tempDir.path, 'camera_config.json');
      final service = LocalCameraConfigService(customFilePath: filePath);

      final inicial = await service.cargar();
      expect(inicial.camaraNombre, isNull);
      expect(inicial.modoCodigoBarras, isTrue);
      expect(inicial.previewZoom, equals(1.0));
      expect(inicial.luzPantalla, isFalse);
      expect(inicial.nivelLuz, equals(0.0));

      const modificada = ConfiguracionCamara(
        camaraNombre: 'motorola edge 60 fusion',
        camaraActiva: false,
        modoCodigoBarras: false,
        marcoVertical: true,
        previewZoom: 1.6,
        modoEspejo: true,
        autoEscaneo: false,
        luzPantalla: true,
        nivelLuz: 0.55,
      );
      await service.guardar(modificada);

      final recargada = await service.cargar();
      expect(recargada.camaraNombre, equals('motorola edge 60 fusion'));
      expect(recargada.camaraActiva, isFalse);
      expect(recargada.modoCodigoBarras, isFalse);
      expect(recargada.marcoVertical, isTrue);
      expect(recargada.previewZoom, equals(1.6));
      expect(recargada.modoEspejo, isTrue);
      expect(recargada.autoEscaneo, isFalse);
      expect(recargada.luzPantalla, isTrue);
      expect(recargada.nivelLuz, equals(0.55));
    });

    test('retorna valores por defecto si el JSON está corrupto', () async {
      final tempDir = await Directory.systemTemp.createTemp('cam_cfg_corrupt_');
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final filePath = p.join(tempDir.path, 'camera_config.json');
      await File(filePath).writeAsString('{corrupt_json');

      final service = LocalCameraConfigService(customFilePath: filePath);
      final cargada = await service.cargar();
      expect(cargada.previewZoom, equals(1.0));
      expect(cargada.autoEscaneo, isTrue);
    });
  });
}

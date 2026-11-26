import '../entities/configuracion_camara.dart';

/// Contrato para cargar y guardar localmente la configuración de la cámara.
abstract interface class CameraConfigService {
  /// Carga la configuración guardada o retorna valores predeterminados.
  Future<ConfiguracionCamara> cargar();

  /// Persiste la configuración seleccionada por el operador.
  Future<void> guardar(ConfiguracionCamara config);
}

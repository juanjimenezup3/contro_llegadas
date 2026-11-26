/// Configuración persistente de cámara para el escáner embebido.
class ConfiguracionCamara {
  const ConfiguracionCamara({
    this.camaraNombre,
    this.camaraActiva = true,
    this.modoCodigoBarras = true,
    this.marcoVertical = false,
    this.previewZoom = 1.0,
    this.modoEspejo = false,
    this.autoEscaneo = true,
    this.luzPantalla = false,
    this.nivelLuz = 0.0,
  });

  factory ConfiguracionCamara.fromJson(Map<String, dynamic> json) {
    final rawZoom = (json['previewZoom'] as num?)?.toDouble() ?? 1.0;
    const allowedZooms = [1.0, 1.6, 2.2];
    final zoom = allowedZooms.contains(rawZoom) ? rawZoom : 1.0;

    final rawNivelLuz = (json['nivelLuz'] as num?)?.toDouble() ?? 0.0;
    final nivelLuz = rawNivelLuz.clamp(-0.30, 1.00);

    final rawNombre = (json['camaraNombre'] as String?)?.trim();
    final camaraNombre =
        (rawNombre == null || rawNombre.isEmpty) ? null : rawNombre;

    return ConfiguracionCamara(
      camaraNombre: camaraNombre,
      camaraActiva: (json['camaraActiva'] as bool?) ?? true,
      modoCodigoBarras: (json['modoCodigoBarras'] as bool?) ?? true,
      marcoVertical: (json['marcoVertical'] as bool?) ?? false,
      previewZoom: zoom,
      modoEspejo: (json['modoEspejo'] as bool?) ?? false,
      autoEscaneo: (json['autoEscaneo'] as bool?) ?? true,
      luzPantalla: (json['luzPantalla'] as bool?) ?? false,
      nivelLuz: nivelLuz,
    );
  }

  final String? camaraNombre;
  final bool camaraActiva;
  final bool modoCodigoBarras;
  final bool marcoVertical;
  final double previewZoom;
  final bool modoEspejo;
  final bool autoEscaneo;
  final bool luzPantalla;
  final double nivelLuz;

  ConfiguracionCamara copyWith({
    String? camaraNombre,
    bool clearCamaraNombre = false,
    bool? camaraActiva,
    bool? modoCodigoBarras,
    bool? marcoVertical,
    double? previewZoom,
    bool? modoEspejo,
    bool? autoEscaneo,
    bool? luzPantalla,
    double? nivelLuz,
  }) {
    return ConfiguracionCamara(
      camaraNombre:
          clearCamaraNombre ? null : (camaraNombre ?? this.camaraNombre),
      camaraActiva: camaraActiva ?? this.camaraActiva,
      modoCodigoBarras: modoCodigoBarras ?? this.modoCodigoBarras,
      marcoVertical: marcoVertical ?? this.marcoVertical,
      previewZoom: previewZoom ?? this.previewZoom,
      modoEspejo: modoEspejo ?? this.modoEspejo,
      autoEscaneo: autoEscaneo ?? this.autoEscaneo,
      luzPantalla: luzPantalla ?? this.luzPantalla,
      nivelLuz: (nivelLuz ?? this.nivelLuz).clamp(-0.30, 1.00),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'camaraNombre': camaraNombre,
      'camaraActiva': camaraActiva,
      'modoCodigoBarras': modoCodigoBarras,
      'marcoVertical': marcoVertical,
      'previewZoom': previewZoom,
      'modoEspejo': modoEspejo,
      'autoEscaneo': autoEscaneo,
      'luzPantalla': luzPantalla,
      'nivelLuz': nivelLuz,
    };
  }
}

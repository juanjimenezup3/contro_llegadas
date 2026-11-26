import 'dart:io';

import 'package:flutter/material.dart';

import '../../domain/services/save_dialog_service.dart';
import '../../domain/use_cases/exportar_reporte_excel_use_case.dart';

/// Ejecuta el flujo completo de selección de ruta, exportación Excel y notificación UI.
Future<void> exportarReporteExcelConDialogo({
  required BuildContext context,
  required ExportarReporteExcelUseCase exportarUseCase,
  required SaveDialogService saveDialogService,
  required String defaultFileName,
  String? fecha,
  String? filtroTexto,
}) async {
  try {
    final rutaSeleccionada = await saveDialogService.seleccionarRutaGuardarExcel(
      defaultFileName: defaultFileName,
    );
    if (rutaSeleccionada == null || rutaSeleccionada.trim().isEmpty) {
      return;
    }

    final resultado = await exportarUseCase.exportar(
      rutaDestino: rutaSeleccionada,
      fecha: fecha,
      filtroTexto: filtroTexto,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          'Excel exportado (${resultado.totalRegistros} registros): '
          '${resultado.rutaArchivo}',
        ),
        action: SnackBarAction(
          label: 'Abrir carpeta',
          onPressed: () {
            if (Platform.isWindows) {
              Process.run('explorer.exe', ['/select,${resultado.rutaArchivo}']);
            }
          },
        ),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFB91C1C),
        content: Text('No se pudo exportar el reporte: $error'),
      ),
    );
  }
}

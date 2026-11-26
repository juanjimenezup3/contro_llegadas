import 'dart:io';

import 'package:excel/excel.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/text_normalizer.dart';
import '../../../domain/entities/empleado.dart';

/// Lector de empleados desde el archivo Excel `PROVE.xlsx` en modo solo lectura.
class ProveExcelReader {
  const ProveExcelReader();

  static const String defaultSheetName = 'PERSONAL FIJO';

  /// Lee el archivo en [filePath] sin modificarlo y retorna la lista de [Empleado].
  Future<List<Empleado>> leerDesdeArchivo(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw AppException('No se encontró el archivo Excel: $filePath');
    }

    final List<int> bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (error) {
      throw AppException(
        'No fue posible leer el archivo Excel "$filePath". '
        'Si está abierto con bloqueo exclusivo, ciérrelo e intente de nuevo.',
        cause: error,
      );
    }

    return leerDesdeBytes(bytes);
  }

  /// Decodifica bytes `.xlsx` y extrae los empleados normalizados.
  List<Empleado> leerDesdeBytes(List<int> bytes) {
    final Excel excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (error) {
      throw AppException(
        'El archivo no tiene un formato .xlsx válido.',
        cause: error,
      );
    }

    if (excel.tables.isEmpty) {
      throw const AppException('El archivo Excel no contiene hojas.');
    }

    final sheet =
        excel.tables[defaultSheetName] ?? excel.tables.values.first;
    final rows = sheet.rows;

    final headerInfo = _findHeaderRow(rows);
    if (headerInfo == null) {
      throw const AppException(
        'No se encontraron las columnas requeridas "NOMBRE" y "CEDULA" en el Excel.',
      );
    }

    final empleados = <Empleado>[];
    final seenCedulas = <String, int>{};
    String? puestoActual;

    for (var rowIdx = headerInfo.rowIndex + 1; rowIdx < rows.length; rowIdx++) {
      final row = rows[rowIdx];
      final excelRowNumber = rowIdx + 1;

      final rawPuesto = headerInfo.puestoColIndex != null
          ? _extractCellText(row, headerInfo.puestoColIndex!)
          : '';
      if (rawPuesto.trim().isNotEmpty) {
        puestoActual = TextNormalizer.normalizeName(rawPuesto);
      }

      final rawNombre = _extractCellText(row, headerInfo.nombreColIndex);
      final rawCedula = _extractCellText(row, headerInfo.cedulaColIndex);

      if (rawNombre.trim().isEmpty && rawCedula.trim().isEmpty) {
        continue;
      }

      if (rawNombre.trim().isEmpty || rawCedula.trim().isEmpty) {
        throw AppException(
          'Fila $excelRowNumber incompleta: faltan nombre o cédula.',
        );
      }

      final nombre = TextNormalizer.normalizeName(rawNombre);
      final String cedula;
      try {
        cedula = TextNormalizer.normalizeCedula(rawCedula);
      } on AppException catch (error) {
        throw AppException(
          'Fila $excelRowNumber ($nombre): ${error.message}',
          cause: error,
        );
      }

      final previousRow = seenCedulas[cedula];
      if (previousRow != null) {
        throw AppException(
          'Cédula duplicada en el Excel: $cedula '
          '(filas $previousRow y $excelRowNumber).',
        );
      }
      seenCedulas[cedula] = excelRowNumber;

      empleados.add(
        Empleado(
          cedula: cedula,
          nombre: nombre,
          puestoTrabajo: puestoActual,
          estado: EstadoEmpleado.activo,
        ),
      );
    }

    return empleados;
  }

  _HeaderColumns? _findHeaderRow(List<List<Data?>> rows) {
    for (var rowIdx = 0; rowIdx < rows.length; rowIdx++) {
      final row = rows[rowIdx];
      int? nombreCol;
      int? cedulaCol;
      int? puestoCol;

      for (var colIdx = 0; colIdx < row.length; colIdx++) {
        final header = TextNormalizer.normalizeName(
          _extractCellText(row, colIdx),
        ).toUpperCase();
        if (header == 'NOMBRE') {
          nombreCol = colIdx;
        } else if (header == 'CEDULA' || header == 'CÉDULA') {
          cedulaCol = colIdx;
        } else if (header == 'PUESTO DE TRABAJO') {
          puestoCol = colIdx;
        }
      }

      if (nombreCol != null && cedulaCol != null) {
        return _HeaderColumns(
          rowIndex: rowIdx,
          nombreColIndex: nombreCol,
          cedulaColIndex: cedulaCol,
          puestoColIndex: puestoCol,
        );
      }
    }
    return null;
  }

  String _extractCellText(List<Data?> row, int colIndex) {
    if (colIndex < 0 || colIndex >= row.length) {
      return '';
    }
    final cellValue = row[colIndex]?.value;
    if (cellValue == null) {
      return '';
    }
    return switch (cellValue) {
      TextCellValue() => cellValue.value.toString(),
      IntCellValue() => cellValue.value.toString(),
      DoubleCellValue() => cellValue.value == cellValue.value.truncateToDouble()
          ? cellValue.value.toInt().toString()
          : cellValue.value.toString(),
      FormulaCellValue() => cellValue.formula,
      BoolCellValue() => cellValue.value.toString(),
      DateCellValue() => cellValue.asDateTimeLocal().toIso8601String(),
      DateTimeCellValue() => cellValue.asDateTimeLocal().toIso8601String(),
      TimeCellValue() => cellValue.toString(),
    };
  }
}

class _HeaderColumns {
  const _HeaderColumns({
    required this.rowIndex,
    required this.nombreColIndex,
    required this.cedulaColIndex,
    required this.puestoColIndex,
  });

  final int rowIndex;
  final int nombreColIndex;
  final int cedulaColIndex;
  final int? puestoColIndex;
}

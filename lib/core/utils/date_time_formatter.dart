/// Utilidades puras para formatear fechas y horas en formatos estándar ISO locales.
abstract final class DateTimeFormatter {
  /// Formatea una fecha como `YYYY-MM-DD`.
  static String formatDate(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Formatea una hora como `HH:mm:ss`.
  static String formatTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final second = value.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }

  /// Formatea fecha y hora completas como `YYYY-MM-DDTHH:mm:ss`.
  static String formatDateTime(DateTime value) {
    return '${formatDate(value)}T${formatTime(value)}';
  }

  /// Convierte una hora en formato 24h (`HH:mm:ss` o `HH:mm`) a `hh:mm AM/PM`.
  static String formatTime12h(String hora24) {
    final parts = hora24.trim().split(':');
    if (parts.length < 2) {
      return hora24;
    }
    final hour24 = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour24 == null || minute == null) {
      return hora24;
    }

    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = switch (hour24 % 12) {
      0 => 12,
      final h => h,
    };
    return '${hour12.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
  }

  /// Convierte una fecha ISO (`YYYY-MM-DD`) a formato legible (`DD/MM/YYYY`).
  static String formatDateFriendly(String fechaIso) {
    final parts = fechaIso.trim().split('-');
    if (parts.length != 3) {
      return fechaIso;
    }
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
}

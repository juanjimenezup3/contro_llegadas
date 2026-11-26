import 'package:control_llegadas/core/utils/date_time_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DateTimeFormatter', () {
    test('formatea fecha, hora y fechaHora en ISO local', () {
      final dt = DateTime(2026, 11, 25, 7, 3, 21);

      expect(DateTimeFormatter.formatDate(dt), equals('2026-11-25'));
      expect(DateTimeFormatter.formatTime(dt), equals('07:03:21'));
      expect(
        DateTimeFormatter.formatDateTime(dt),
        equals('2026-11-25T07:03:21'),
      );
      expect(
        DateTimeFormatter.formatDateFriendly('2026-11-25'),
        equals('25/11/2026'),
      );
    });

    test('convierte horas 24h a formato 12h AM/PM', () {
      expect(DateTimeFormatter.formatTime12h('07:03:21'), equals('07:03 AM'));
      expect(DateTimeFormatter.formatTime12h('00:15:00'), equals('12:15 AM'));
      expect(DateTimeFormatter.formatTime12h('12:00:00'), equals('12:00 PM'));
      expect(DateTimeFormatter.formatTime12h('14:25:00'), equals('02:25 PM'));
    });
  });
}

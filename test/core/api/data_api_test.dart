import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';

void main() {
  group('formattaConOffset', () {
    test('scrive l\'offset positivo', () {
      expect(
        formattaConOffset(
          DateTime.utc(2026, 12, 16, 9, 5, 7),
          const Duration(hours: 1),
        ),
        '2026-12-16T10:05:07+01:00',
      );
    });

    test('scrive l\'offset negativo', () {
      expect(
        formattaConOffset(
          DateTime.utc(2026, 7, 4, 3),
          const Duration(hours: -5),
        ),
        '2026-07-03T22:00:00-05:00',
      );
    });

    test('scrive un offset con i minuti', () {
      expect(
        formattaConOffset(
          DateTime.utc(2026, 12, 16, 0),
          const Duration(hours: 5, minutes: 30),
        ),
        '2026-12-16T05:30:00+05:30',
      );
      expect(
        formattaConOffset(
          DateTime.utc(2026, 12, 16, 0),
          const Duration(hours: -3, minutes: -30),
        ),
        '2026-12-15T20:30:00-03:30',
      );
    });

    test('UTC si scrive +00:00, non Z', () {
      expect(
        formattaConOffset(DateTime.utc(2026, 1, 2, 3, 4, 5), Duration.zero),
        '2026-01-02T03:04:05+00:00',
      );
    });

    test('toglie le frazioni di secondo', () {
      expect(
        formattaConOffset(
          DateTime.utc(2026, 1, 2, 3, 4, 5, 987, 654),
          Duration.zero,
        ),
        '2026-01-02T03:04:05+00:00',
      );
    });

    test('ai cambi dell\'ora legale l\'offset cambia, l\'istante no', () {
      // Italia, 2026: il 29 marzo alle 01:00 UTC si passa da +01:00 a +02:00.
      expect(
        formattaConOffset(
          DateTime.utc(2026, 3, 29, 0, 59),
          const Duration(hours: 1),
        ),
        '2026-03-29T01:59:00+01:00',
      );
      expect(
        formattaConOffset(
          DateTime.utc(2026, 3, 29, 1),
          const Duration(hours: 2),
        ),
        '2026-03-29T03:00:00+02:00',
      );
      // Il 25 ottobre alle 01:00 UTC si torna a +01:00.
      expect(
        formattaConOffset(
          DateTime.utc(2026, 10, 25, 0, 59),
          const Duration(hours: 2),
        ),
        '2026-10-25T02:59:00+02:00',
      );
      expect(
        formattaConOffset(
          DateTime.utc(2026, 10, 25, 1),
          const Duration(hours: 1),
        ),
        '2026-10-25T02:00:00+01:00',
      );
    });
  });

  group('formattaDataOra', () {
    // Il fuso del PC che esegue la prova non è noto: si controlla la forma e
    // che sia lo stesso istante, non un valore fisso.
    final forma = RegExp(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d[+-]\d\d:\d\d$');

    test('un DateTime locale ha l\'offset', () {
      final locale = DateTime(2026, 12, 16, 10, 30);
      final testo = formattaDataOra(locale);

      expect(testo, matches(forma));
      expect(DateTime.parse(testo).isAtSameMomentAs(locale), isTrue);
    });

    test('un DateTime UTC ha l\'offset del PC', () {
      final utc = DateTime.utc(2026, 6, 1, 12);
      final testo = formattaDataOra(utc);

      expect(testo, matches(forma));
      expect(DateTime.parse(testo).isAtSameMomentAs(utc), isTrue);
    });
  });

  test('leggiDataOra porta la data nel fuso del PC', () {
    final letta = leggiDataOra('2026-12-16T10:05:07+01:00');

    expect(letta.isUtc, isFalse);
    expect(letta.isAtSameMomentAs(DateTime.utc(2026, 12, 16, 9, 5, 7)), isTrue);
  });
}

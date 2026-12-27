import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/invio_scrittura.dart';

/// Il 409 come lo legge `ClientApi`: `dettagli` è l'elenco del Server
/// (backend, `lavoro_in_sospeso.py`).
ErroreServer _sospeso(
  Object? dettagli, {
  String codice = 'LAVORO_IN_SOSPESO',
}) => ErroreServer(
  statoHttp: 409,
  codice: codice,
  messaggio: 'Messaggio di prova.',
  dettagli: dettagli,
);

void main() {
  group('LavoroInSospeso', () {
    test('una riga per ogni PC, con la nota su quello silenzioso', () {
      final sospeso = LavoroInSospeso.daErrore(
        _sospeso([
          {'dispositivo': 'PC-A', 'operazioni': null, 'silenzioso': true},
          {'dispositivo': 'PC-B', 'operazioni': 2, 'silenzioso': false},
        ]),
      )!;

      expect(sospeso.pc, hasLength(2));
      expect(
        sospeso.riepilogo,
        'PC: PC-A\n'
        'Il PC non si collega da più di 5 minuti: potrebbe avere lavoro non '
        'inviato.\n'
        'PC: PC-B, operazioni da inviare: 2',
      );
    });

    test('una forma diversa non fa cadere: resta la conferma', () {
      for (final dettagli in [
        null,
        'testo',
        {'dispositivo': 'PC-A'},
        ['testo', 3],
      ]) {
        final sospeso = LavoroInSospeso.daErrore(_sospeso(dettagli));
        expect(sospeso, isNotNull);
        expect(sospeso!.riepilogo, isNull);
      }
    });

    test('un altro codice non è un lavoro in sospeso', () {
      expect(
        LavoroInSospeso.daErrore(_sospeso(null, codice: 'PC_REVOCATO')),
        isNull,
      );
    });
  });
}

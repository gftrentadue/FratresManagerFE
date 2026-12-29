import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/features/anagrafica/dati/lettura_scheda.dart';
import 'package:fratres_manager/features/anagrafica/dominio/scheda.dart';
import 'package:fratres_manager/features/anagrafica/dominio/testi_scheda.dart';

import 'dati_prova.dart';

Giorno _g(String testo) => Giorno.daApi(testo);

PeriodoScheda _periodo(
  String dal,
  String al, {
  String categoria = 'SANITARIO',
}) => PeriodoScheda.daJson(periodoJson(dal: dal, al: al, categoria: categoria));

String? _fine(List<PeriodoScheda> periodi, {String oggi = '2026-12-29'}) =>
    fineNonDisponibilita(periodi, 'SANITARIO', _g(oggi))?.perApi;

void main() {
  group('lettura della scheda', () {
    test('con i soli dati obbligatori', () {
      final scheda = Scheda.daJson(schedaJson());

      expect(scheda.cognomeNome, 'Prova Anna');
      expect(scheda.dataNascita, isNull);
      expect(scheda.anonimizzata, isFalse);
      expect(scheda.versione, 3);
      expect(scheda.primaDataUtile, _g('2027-03-12'));
      expect(scheda.periodi, isEmpty);
    });

    test('con periodi, donazioni, consensi e avvisi', () {
      final scheda = Scheda.daJson({
        ...schedaJson(),
        'periodi': [periodoJson()],
        'donazioni': [donazioneJson(centro: null)],
        'consensi': [consensoJson(raccoltoIl: null, modo: null)],
        'segnalazioni': [segnalazioneJson()],
      });

      expect(scheda.periodi.single.dataFine, _g('2999-12-31'));
      expect(scheda.donazioni.single.centro, isNull);
      expect(scheda.consensi.single.raccoltoIl, isNull);
      expect(scheda.segnalazioni.single.gestitaIl, isNull);
    });

    test('un campo mancante o di un altro tipo non si legge', () {
      expect(
        () => Scheda.daJson(schedaJson()..remove('versione')),
        throwsA(isA<TypeError>()),
      );
      expect(
        () => Scheda.daJson({...schedaJson(), 'data_nascita': '05/02/1980'}),
        throwsFormatException,
      );
    });
  });

  group('fino a quando dura un periodo in corso', () {
    test('senza periodi in corso non c\'è', () {
      expect(_fine([]), isNull);
      expect(_fine([_periodo('2027-01-01', '2027-02-01')]), isNull);
      expect(_fine([_periodo('2026-01-01', '2026-12-28')]), isNull);
    });

    test('il giorno di inizio e quello di fine sono compresi', () {
      expect(_fine([_periodo('2026-12-29', '2027-01-10')]), '2027-01-10');
      expect(_fine([_periodo('2026-01-01', '2026-12-29')]), '2026-12-29');
    });

    test('sovrapposti e contigui si concatenano, oltre l\'anno', () {
      expect(
        _fine([
          _periodo('2027-02-01', '2027-02-20'),
          _periodo('2026-12-01', '2026-12-31'),
          _periodo('2027-01-01', '2027-01-31'),
        ]),
        '2027-02-20',
      );
    });

    test('tra due periodi in corso vale quello che finisce dopo', () {
      expect(
        _fine([
          _periodo('2026-12-01', '2027-01-05'),
          _periodo('2026-12-20', '2027-03-01'),
        ]),
        '2027-03-01',
      );
    });

    test('con un giorno di stacco si ferma', () {
      expect(
        _fine([
          _periodo('2026-12-01', '2026-12-31'),
          _periodo('2027-01-02', '2027-01-31'),
        ]),
        '2026-12-31',
      );
    });

    test('conta solo la categoria chiesta', () {
      expect(
        _fine([_periodo('2026-12-01', '2027-01-31', categoria: 'PERSONALE')]),
        isNull,
      );
    });
  });

  group('come si scrivono i valori', () {
    test('giorni preferiti', () {
      expect(testoGiorniPreferiti(null), 'Tutti i giorni');
      expect(testoGiorniPreferiti(127), 'Tutti i giorni');
      expect(testoGiorniPreferiti(96), 'Solo weekend');
      expect(testoGiorniPreferiti(112), 'Venerdì–domenica');
      expect(testoGiorniPreferiti(1 | 4 | 64), 'Lunedì, mercoledì, domenica');
      expect(testoGiorniPreferiti(200), '200');
    });

    test('avvisi di età, anche con una soglia nuova', () {
      expect(
        testoSegnalazione('ETA_48'),
        'Compiuti 48 anni: verificare l\'età fertile',
      );
      expect(testoSegnalazione('ETA_67'), 'Compiuti 67 anni');
    });

    test('un valore che il client non conosce resta com\'è', () {
      for (final testo in [
        testoSesso,
        testoFattoreRh,
        testoMotivoNonAttivo,
        testoControllo,
        testoCategoria,
        testoFonte,
        testoCanale,
        testoTipoConsenso,
        testoStatoConsenso,
        testoModoConsenso,
        testoSegnalazione,
      ]) {
        expect(testo('NUOVO'), 'NUOVO');
      }
      expect(testoNessunaData('NUOVO'), 'Nessuna: NUOVO');
      expect(testoNessunaData(null), 'Nessuna');
    });
  });

  group('la scheda che resta dopo un\'unione', () {
    ErroreServer errore(Object? dettagli, {String codice = 'SCHEDA_UNITA'}) =>
        ErroreServer(
          statoHttp: 404,
          codice: codice,
          messaggio: 'Messaggio di prova.',
          dettagli: dettagli,
        );

    test('si legge dai dettagli', () {
      expect(
        idSchedaCheResta(
          errore([
            {'id': idDonatore(7), 'matricola': 7},
          ]),
        ),
        idDonatore(7),
      );
    });

    test('con un\'altra forma o un altro codice non c\'è', () {
      expect(idSchedaCheResta(errore(null)), isNull);
      expect(idSchedaCheResta(errore(<Object?>[])), isNull);
      expect(
        idSchedaCheResta(
          errore([
            {'matricola': 7},
          ]),
        ),
        isNull,
      );
      expect(
        idSchedaCheResta(
          errore([
            {'id': 'x'},
          ], codice: 'ALTRO'),
        ),
        isNull,
      );
      expect(idSchedaCheResta(const ErroreRete()), isNull);
      expect(idSchedaCheResta(null), isNull);
    });
  });
}

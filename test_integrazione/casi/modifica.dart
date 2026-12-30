/// Le modifiche dalla scheda (FE-2, P6) contro il Server vero, con i corpi che
/// compongono le finestre. Dati tutti sintetici.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';
import 'package:fratres_manager/features/anagrafica/dati/lettura_scheda.dart';
import 'package:fratres_manager/features/anagrafica/dominio/modifica_donatore.dart';
import 'package:fratres_manager/features/anagrafica/dominio/scheda.dart';
import 'package:fratres_manager/features/anagrafica/interfaccia/esito_scheda.dart';

import '../ambiente.dart';
import 'donatori.dart';

void proveModifica() {
  group('modifica della scheda', () {
    late PcDiProva admin;

    setUpAll(() async {
      admin = PcDiProva('PC-MODIFICA');
      await admin.entra(nomeAmministratore);
    });
    tearDownAll(() => admin.chiudi());

    Future<RispostaScrittura> scrivi(
      String percorso,
      Map<String, Object?> corpo, {
      int? versione,
    }) => admin.contenitore
        .read(servizioScritturaProvider)
        .esegui(
          'POST',
          percorso,
          operazione: admin.operazione(),
          corpo: corpo,
          versione: versione,
        );

    Future<Scheda> nuova(
      int numero,
      String nome, [
      Map<String, Object?> altro = const {},
    ]) async {
      final risposta = await admin.donatori.crea(admin.operazione(), {
        'cognome': 'Modificaprova',
        'nome': nome,
        'codice_fiscale': codiceFiscaleSintetico(numero),
        ...altro,
      });
      return admin.donatori.scheda(risposta.id);
    }

    Future<RispostaScrittura> modifica(
      Scheda letta,
      Map<String, Object?> campi,
    ) => admin.donatori.modifica(
      admin.operazione(),
      id: letta.id,
      versione: letta.versione,
      campi: campi,
    );

    Future<Scheda> rileggi(Scheda scheda) => admin.donatori.scheda(scheda.id);

    test('tutti i campi delle tre sezioni si cambiano e si svuotano', () async {
      var scheda = await nuova(101, 'Sezioni');
      final comune = (await admin.elenchi.cercaComuni('citta es')).single;

      final pieni =
          <Map<String, Object?> Function(Scheda), Map<String, Object?>>{
            valoriAnagrafica: {
              'cognome': 'Modificaprova',
              'nome': 'Cambiata',
              'sesso': 'F',
              'data_nascita': '1990-02-05',
              'luogo_nascita_codice': comune.codiceCatastale,
              'codice_fiscale': codiceFiscaleSintetico(102),
            },
            valoriRecapiti: {
              'indirizzo': 'Via di Prova',
              'civico': '7',
              'cap': '00000',
              'comune_residenza': 'Frazione inventata',
              'telefono': '000 700 0101',
              'telefono_2': '000 700 0102',
              'email': 'modifica@example.com',
              'consenso_privacy_il': '2026-01-15',
            },
            valoriSanitari: {
              'gruppo_sanguigno': 'AB',
              'fattore_rh': '-',
              'giorni_preferiti': 96,
              'preferenze_contatto': 'Dopo le 18',
              'note': 'Scheda di prova',
            },
          };
      for (final MapEntry(key: valori, value: nuovi) in pieni.entries) {
        final campi = soloCambiati(valori(scheda), nuovi);
        final risposta = await modifica(scheda, campi);
        expect(risposta.versione, scheda.versione + 1);
        scheda = await rileggi(scheda);
        expect(valori(scheda), nuovi);
      }

      // Cognome, nome e codice fiscale restano; il resto si svuota.
      const restano = {'cognome', 'nome', 'codice_fiscale'};
      for (final valori in pieni.keys) {
        final prima = valori(scheda);
        final vuoti = {
          for (final campo in prima.keys)
            campo: restano.contains(campo) ? prima[campo] : null,
        };
        await modifica(scheda, soloCambiati(prima, vuoti));
        scheda = await rileggi(scheda);
        expect(valori(scheda), vuoti);
      }
    });

    test('non attivo con una prenotazione: avviso; motivo corretto; ritorno '
        'attivo senza motivo', () async {
      var scheda = await nuova(103, 'Prenotata', {
        'data_nascita': '1990-04-09',
      });
      final oggi = DateTime.now();
      final giornata = await scrivi('/giornate', {
        'data': Giorno.daData(DateTime(oggi.year, oggi.month, oggi.day + 90))
            .perApi,
        'stato': 'PUBBLICATA',
      });
      await scrivi('/prenotazioni', {
        'donatore_id': scheda.id,
        'giornata_id': giornata.id,
      });
      scheda = await rileggi(scheda);

      final campi = campiStato(scheda, 'NON_ATTIVO', 'NON_VIENE_PIU');
      final risposta = await modifica(scheda, campi);

      expect(risposta.avviso?.codice, 'PRENOTAZIONE_ANNULLATA');
      expect(
        schedaCambiata(
          versioneLetta: scheda.versione,
          versioneRisposta: risposta.versione,
          campi: campi,
        ),
        isFalse,
      );
      scheda = await rileggi(scheda);
      expect(scheda.statoMostrato, 'NON_ATTIVO');
      expect(scheda.motivoNonAttivo, 'NON_VIENE_PIU');

      await modifica(
        scheda,
        campiStato(scheda, 'NON_ATTIVO', 'NON_IDONEO_PERMANENTE'),
      );
      scheda = await rileggi(scheda);
      expect(scheda.motivoNonAttivo, 'NON_IDONEO_PERMANENTE');

      await modifica(scheda, campiStato(scheda, 'ATTIVO', null));
      scheda = await rileggi(scheda);
      expect(scheda.stato, 'ATTIVO');
      expect(scheda.motivoNonAttivo, isNull);
    });

    test('età fertile: la verifica si registra, ripeterla non cambia la '
        'versione, e senza «F» si svuota', () async {
      var scheda = await nuova(104, 'Verifica', {
        'sesso': 'F',
        'data_nascita': '2000-01-01',
      });
      expect(scheda.etaFertileVerificataIl, isNull);

      final prima = await modifica(scheda, {'eta_fertile': true});
      expect(prima.versione, scheda.versione + 1);
      scheda = await rileggi(scheda);
      expect(scheda.etaFertileVerificataIl, scheda.oggi);

      final seconda = await modifica(scheda, {'eta_fertile': true});
      expect(seconda.versione, scheda.versione);

      await modifica(scheda, {'sesso': 'M'});
      scheda = await rileggi(scheda);
      expect(scheda.etaFertile, isNull);
      expect(scheda.etaFertileVerificataIl, isNull);
    });

    test('«Togli il segno»: il Server accetta i due corpi', () async {
      final scheda = await nuova(105, 'Segni');

      // Senza segno non c'è niente da cambiare: la versione resta.
      for (final campi in <Map<String, Object?>>[
        {'telefono_da_verificare': false},
        {'da_rivedere': null},
      ]) {
        final risposta = await modifica(scheda, campi);
        expect(risposta.versione, scheda.versione, reason: '$campi');
      }
    });

    test('con una versione vecchia vale comunque, e lo si riconosce', () async {
      final letta = await nuova(106, 'Vecchia');
      await modifica(letta, {'note': 'Di un altro operatore'});

      final campi = {'telefono': '000 700 0106'};
      final risposta = await modifica(letta, campi);

      expect(
        schedaCambiata(
          versioneLetta: letta.versione,
          versioneRisposta: risposta.versione,
          campi: campi,
        ),
        isTrue,
      );
      final scheda = await rileggi(letta);
      expect(scheda.telefono, '000 700 0106');
      expect(scheda.note, 'Di un altro operatore');
    });

    test(
      'i rifiuti che chiudono la finestra, e quelli del codice fiscale',
      () async {
        final resta = await nuova(107, 'Resta');
        final assorbita = await nuova(108, 'Assorbita');
        final anonima = await nuova(109, 'Anonima');
        final cancellata = await nuova(110, 'Cancellata');

        final doppione = await erroreDi(
          modifica(assorbita, {'codice_fiscale': resta.codiceFiscale}),
          'CODICE_FISCALE_GIA_PRESENTE',
        );
        expect(idSchedaStessoCodice(doppione), resta.id);
        await erroreDi(
          modifica(resta, {'codice_fiscale': null}),
          'CODICE_FISCALE_OBBLIGATORIO',
        );

        final anteprima = await admin.client.chiedi(
          'GET',
          '/unioni/anteprima',
          parametri: {'scheda_a': resta.id, 'scheda_b': assorbita.id},
          converti: (json) => json! as Map<String, Object?>,
        );
        await scrivi('/unioni', {
          'resta_id': resta.id,
          'assorbita_id': assorbita.id,
          'versione_resta': resta.versione,
          'versione_assorbita': assorbita.versione,
          'scelta_campi': {
            for (final campo in anteprima['campi']! as List<Object?>)
              if ((campo! as Map)['in_conflitto'] == true)
                (campo as Map)['gruppo'] as String: 'RESTA',
          },
        });
        await scrivi('/donatori/${anonima.id}/anonimizza', {
          'nota': 'Prova',
        }, versione: anonima.versione);
        await scrivi('/donatori/${cancellata.id}/cancella', {
          'nota': 'Prova',
        }, versione: cancellata.versione);

        for (final (scheda, codice) in [
          (assorbita, 'SCHEDA_UNITA'),
          (anonima, 'SCHEDA_ANONIMIZZATA'),
          (cancellata, 'DONATORE_NON_TROVATO'),
        ]) {
          await erroreDi(modifica(scheda, {'note': 'Tardi'}), codice);
          expect(codiciSchedaCambiata, contains(codice));
        }
      },
    );
  });
}

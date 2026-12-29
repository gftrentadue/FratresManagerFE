/// La scheda del donatore (FE-2, P4) contro il Server vero. I donatori e la
/// loro storia li crea questo file, tutti sintetici.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';
import 'package:fratres_manager/features/anagrafica/dati/lettura_scheda.dart';
import 'package:fratres_manager/features/anagrafica/dominio/testi_scheda.dart';

import '../ambiente.dart';
import 'donatori.dart';

void proveScheda() {
  group('scheda del donatore', () {
    late PcDiProva admin;
    final adesso = DateTime.now();

    Giorno fra(int giorni) => Giorno.daData(
      DateTime.utc(adesso.year, adesso.month, adesso.day + giorni),
    );

    Future<RispostaScrittura> scrivi(
      String metodo,
      String percorso,
      Map<String, Object?> corpo, {
      int? versione,
    }) => admin.contenitore
        .read(servizioScritturaProvider)
        .esegui(
          metodo,
          percorso,
          operazione: admin.operazione(),
          corpo: corpo,
          versione: versione,
        );

    Future<RispostaScrittura> crea(
      int numero,
      String nome, [
      Map<String, Object?> altro = const {},
    ]) => scrivi('POST', '/donatori', {
      'cognome': 'Schedaprova',
      'nome': nome,
      'codice_fiscale': codiceFiscaleSintetico(numero),
      ...altro,
    });

    setUpAll(() async {
      admin = PcDiProva('PC-SCHEDA');
      await admin.entra(nomeAmministratore);
    });
    tearDownAll(() => admin.chiudi());

    test('con anagrafica, periodo, donazione e consenso', () async {
      final nuovo = await crea(11, 'Completa', {
        'sesso': 'F',
        'data_nascita': '1990-04-09',
        'luogo_nascita_codice': 'X001',
        'indirizzo': 'Via di Prova',
        'civico': '7',
        'telefono': '000 700 0011',
        'email': 'completa@example.com',
        'gruppo_sanguigno': 'AB',
        'fattore_rh': '-',
        'giorni_preferiti': 96,
        'consenso_privacy_il': '2025-01-15',
        'note': 'Scheda di prova',
      });
      final base = '/donatori/${nuovo.id}';
      final motivo = (await admin.elenchi.motivi()).firstWhere(
        (m) => m.categoria == 'SANITARIO' && !m.automatico,
      );
      final sangue = (await admin.elenchi.tipiDonazione()).singleWhere(
        (t) => t.codice == 'SANGUE_INTERO',
      );
      final sede = (await admin.elenchi.strutture()).singleWhere(
        (s) => s.tipo == 'SEDE',
      );
      await scrivi('POST', '$base/periodi', {
        'motivo_id': motivo.id,
        'data_inizio': fra(-10).perApi,
        'data_fine': fra(10).perApi,
        'note': 'Periodo di prova',
      });
      await scrivi('POST', '$base/donazioni', {
        'data': '2020-01-10',
        'tipo_donazione_id': sangue.id,
        'centro_id': sede.id,
        'nota': 'Donazione di prova',
      });
      await scrivi('POST', '$base/consensi', {
        'canale': 'WHATSAPP',
        'tipo': 'PRENOTAZIONE',
        'stato': 'SI',
        'raccolto_il': '2026-02-03',
        'modo': 'MODULO',
      });

      final scheda = await admin.donatori.scheda(nuovo.id);

      expect(scheda.cognomeNome, 'Schedaprova Completa');
      expect(scheda.luogoNascitaCodice, 'X001');
      expect(scheda.luogoNascita, isNotNull);
      expect(scheda.dataNascita, Giorno.esistente(1990, 4, 9));
      expect(scheda.gruppoSanguigno, 'AB');
      expect(scheda.fattoreRh, '-');
      expect(scheda.giorniPreferiti, 96);
      expect(scheda.consensoPrivacyIl, Giorno.esistente(2025, 1, 15));
      expect(scheda.statoMostrato, 'SOSPESO');
      expect(scheda.idoneoOggi, isFalse);
      expect(scheda.fermaOggi, ['PERIODO']);
      // La prima data utile parte da oggi: è il giorno dopo il periodo (R-10).
      expect(scheda.oggi, fra(0));
      expect(scheda.primaDataUtile, fra(11));
      expect(scheda.anonimizzata, isFalse);

      final periodo = scheda.periodi.single;
      expect(periodo.categoria, 'SANITARIO');
      expect(periodo.motivo, motivo.descrizione);
      expect(periodo.note, 'Periodo di prova');
      expect(
        fineNonDisponibilita(scheda.periodi, 'SANITARIO', fra(0)),
        fra(10),
      );
      final donazione = scheda.donazioni.single;
      expect(donazione.tipoCodice, 'SANGUE_INTERO');
      expect(donazione.centro, sede.nome);
      expect(donazione.fonte, 'MANUALE');
      expect(donazione.conteggiata, isTrue);
      final consenso = scheda.consensi.single;
      expect(consenso.canale, 'WHATSAPP');
      expect(consenso.raccoltoIl, Giorno.esistente(2026, 2, 3));
      expect(consenso.modo, 'MODULO');
      expect(scheda.segnalazioni, isEmpty);
    });

    test('non attivo: stato e motivo, senza idoneità né date (R-9)', () async {
      final nuovo = await crea(12, 'Nonattiva', {'data_nascita': '1990-04-09'});
      await scrivi('PATCH', '/donatori/${nuovo.id}', {
        'stato': 'NON_ATTIVO',
        'motivo_non_attivo': 'NON_VIENE_PIU',
      }, versione: nuovo.versione);

      final scheda = await admin.donatori.scheda(nuovo.id);

      expect(scheda.statoMostrato, 'NON_ATTIVO');
      expect(scheda.motivoNonAttivo, 'NON_VIENE_PIU');
      expect(scheda.idoneoOggi, isNull);
      expect(scheda.fermaOggi, isEmpty);
      expect(scheda.primaDataUtile, isNull);
      expect(scheda.motivoNessunaData, 'NON_ATTIVO');
    });

    test('unita in un\'altra: SCHEDA_UNITA con la scheda che resta', () async {
      final resta = await crea(13, 'Resta');
      final assorbita = await crea(14, 'Assorbita');
      final anteprima = await admin.client.chiedi(
        'GET',
        '/unioni/anteprima',
        parametri: {'scheda_a': resta.id, 'scheda_b': assorbita.id},
        converti: (json) => json! as Map<String, Object?>,
      );
      await scrivi('POST', '/unioni', {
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

      final errore = await erroreDi(
        admin.donatori.scheda(assorbita.id),
        'SCHEDA_UNITA',
      );

      expect(idSchedaCheResta(errore), resta.id);
      expect((await admin.donatori.scheda(resta.id)).nome, 'Resta');
    });

    test('anonimizzata: si legge, con il solo anno di nascita', () async {
      final nuovo = await crea(15, 'Daanonimizzare', {
        'data_nascita': '1975-06-20',
        'telefono': '000 700 0015',
      });
      await scrivi('POST', '/donatori/${nuovo.id}/anonimizza', {
        'nota': 'Prova',
      }, versione: nuovo.versione);

      final scheda = await admin.donatori.scheda(nuovo.id);

      expect(scheda.anonimizzata, isTrue);
      expect(scheda.dataNascita, Giorno.esistente(1975, 1, 1));
      expect(scheda.codiceFiscale, isNull);
      expect(scheda.telefono, isNull);
    });

    test('cancellata: non trovata', () async {
      final nuovo = await crea(16, 'Dacancellare');
      await scrivi('POST', '/donatori/${nuovo.id}/cancella', {
        'nota': 'Prova',
      }, versione: nuovo.versione);

      await erroreDi(admin.donatori.scheda(nuovo.id), 'DONATORE_NON_TROVATO');
    });

    test('LIVELLO_3 non apre la scheda', () async {
      final nuovo = await crea(17, 'Riservata');
      final terzo = await creaUtenza(admin, ruolo: Ruolo.livello3);
      final pc = PcDiProva('PC-SCHEDA-L3');
      addTearDown(pc.chiudi);
      await attiva(admin, pc, terzo);

      await erroreDi(pc.donatori.scheda(nuovo.id), 'PERMESSO_NEGATO');
    });
  });
}

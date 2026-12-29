/// L'inserimento di un donatore (FE-2, P5) contro il Server vero, con il corpo
/// che compone la pagina «Nuovo donatore». Dati tutti sintetici.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/features/anagrafica/dati/lettura_scheda.dart';
import 'package:fratres_manager/features/anagrafica/dominio/nuovo_donatore.dart';

import '../ambiente.dart';
import 'donatori.dart';

void proveInserimento() {
  group('inserimento di un donatore', () {
    late PcDiProva admin;

    setUpAll(() async {
      admin = PcDiProva('PC-INSERIMENTO');
      await admin.entra(nomeAmministratore);
    });
    tearDownAll(() => admin.chiudi());

    Map<String, Object?> obbligatori(int numero, String nome) =>
        corpoNuovoDonatore(
          cognome: 'Inserimentoprova',
          nome: nome,
          codiceFiscale: codiceFiscaleSintetico(numero),
        );

    test('tutti i campi del modulo sono accettati e si rileggono', () async {
      final comune = (await admin.elenchi.cercaComuni('citta es')).single;

      final risposta = await admin.donatori.crea(
        admin.operazione(),
        corpoNuovoDonatore(
          cognome: ' Inserimentoprova ',
          nome: 'Completa',
          // Come può scriverlo l'operatore.
          codiceFiscale: codiceFiscaleSintetico(21).toLowerCase(),
          sesso: 'F',
          dataNascita: Giorno.esistente(1990, 2, 5),
          luogoNascitaCodice: comune.codiceCatastale,
          indirizzo: 'Via di Prova',
          civico: '7',
          cap: '00000',
          comuneResidenza: 'Frazione inventata',
          telefono: '000 700 0021',
          telefono2: '000 700 0022',
          email: 'inserimento@example.com',
          consensoPrivacyIl: Giorno.esistente(2026, 1, 15),
          gruppoSanguigno: '0',
          fattoreRh: '-',
          etaFertile: false,
          giorniPreferiti: 96,
          preferenzeContatto: 'Dopo le 18',
          note: 'Scheda di prova',
        ),
      );

      final scheda = await admin.donatori.scheda(risposta.id);
      expect(risposta.dati['matricola'], scheda.matricola);
      expect(scheda.cognome, 'Inserimentoprova');
      expect(scheda.nome, 'Completa');
      expect(scheda.codiceFiscale, codiceFiscaleSintetico(21));
      expect(scheda.indirizzo, 'Via di Prova');
      expect(scheda.civico, '7');
      expect(scheda.cap, '00000');
      expect(scheda.telefono, '000 700 0021');
      expect(scheda.email, 'inserimento@example.com');
      expect(scheda.sesso, 'F');
      expect(scheda.dataNascita, Giorno.esistente(1990, 2, 5));
      expect(scheda.luogoNascitaCodice, comune.codiceCatastale);
      expect(scheda.comuneResidenza, 'Frazione inventata');
      expect(scheda.telefono2, '000 700 0022');
      expect(scheda.consensoPrivacyIl, Giorno.esistente(2026, 1, 15));
      expect(scheda.gruppoSanguigno, '0');
      expect(scheda.fattoreRh, '-');
      expect(scheda.etaFertile, isFalse);
      expect(scheda.etaFertileVerificataIl, isNotNull);
      expect(scheda.giorniPreferiti, 96);
      expect(scheda.preferenzeContatto, 'Dopo le 18');
      expect(scheda.note, 'Scheda di prova');
      expect(scheda.statoMostrato, 'ATTIVO');
    });

    test('età fertile non scelta: decide il Server, senza verifica', () async {
      final risposta = await admin.donatori.crea(
        admin.operazione(),
        corpoNuovoDonatore(
          cognome: 'Inserimentoprova',
          nome: 'Automatica',
          codiceFiscale: codiceFiscaleSintetico(22),
          sesso: 'F',
          dataNascita: Giorno.esistente(2000, 1, 1),
        ),
      );

      final scheda = await admin.donatori.scheda(risposta.id);
      expect(scheda.etaFertile, isTrue);
      expect(scheda.etaFertileVerificataIl, isNull);
    });

    test('il limite dell\'età fertile è quello del client (DFE-91)', () async {
      final oggi = DateTime.now();
      final nascite = {
        // Il 48° compleanno è oggi, oppure domani, oppure non si sa.
        26: Giorno.daData(DateTime(oggi.year - 48, oggi.month, oggi.day)),
        27: Giorno.daData(DateTime(oggi.year - 48, oggi.month, oggi.day + 1)),
        28: null,
      };

      for (final MapEntry(key: numero, value: nascita) in nascite.entries) {
        final risposta = await admin.donatori.crea(
          admin.operazione(),
          corpoNuovoDonatore(
            cognome: 'Inserimentoprova',
            nome: 'Limite',
            codiceFiscale: codiceFiscaleSintetico(numero),
            sesso: 'F',
            dataNascita: nascita,
          ),
        );

        final scheda = await admin.donatori.scheda(risposta.id);
        final sotto =
            etaDonna(nascita, Giorno.daData(oggi)) == EtaDonna.sottoIlLimite;
        expect(scheda.etaFertile, sotto ? true : null, reason: '$nascita');
        expect(scheda.etaFertileVerificataIl, isNull, reason: '$nascita');
      }
    });

    test('la stessa operazione inviata due volte: una scheda sola', () async {
      final operazione = admin.operazione();
      final corpo = obbligatori(23, 'Ripetuta');

      final prima = await admin.donatori.crea(operazione, corpo);
      final seconda = await admin.donatori.crea(operazione, corpo);

      expect(seconda.id, prima.id);
      expect(seconda.dati['matricola'], prima.dati['matricola']);
    });

    test('codice fiscale già presente: si sa di chi è', () async {
      final prima = await admin.donatori.crea(
        admin.operazione(),
        obbligatori(24, 'Primo'),
      );

      final errore = await erroreDi(
        admin.donatori.crea(admin.operazione(), obbligatori(24, 'Secondo')),
        'CODICE_FISCALE_GIA_PRESENTE',
      );

      expect(idSchedaStessoCodice(errore), prima.id);
      expect(errore.messaggio, contains('${prima.dati['matricola']}'));
    });

    test(
      'il carattere di controllo e la data futura li dice il Server',
      () async {
        final giusto = codiceFiscaleSintetico(25);
        final sbagliato =
            giusto.substring(0, 15) + (giusto.endsWith('A') ? 'B' : 'A');
        expect(controllaCodiceFiscale(sbagliato), isNull);

        await erroreDi(
          admin.donatori.crea(admin.operazione(), {
            ...obbligatori(25, 'Sbagliato'),
            'codice_fiscale': sbagliato,
          }),
          'CODICE_FISCALE_NON_VALIDO',
        );
        await erroreDi(
          admin.donatori.crea(admin.operazione(), {
            ...obbligatori(25, 'Futuro'),
            'data_nascita': '2999-01-01',
          }),
          'DATA_NASCITA_FUTURA',
        );
      },
    );
  });
}

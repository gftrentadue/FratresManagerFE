/// Le utenze (P9).
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/invio_scrittura.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/features/registro/dominio/filtri_registro.dart';
import 'package:fratres_manager/features/utenze/dominio/utenza.dart';

import '../ambiente.dart';

void proveUtenze() {
  group('utenze', () {
    late PcDiProva admin;
    late PcDiProva altro;
    late ({String id, String nomeUtente}) utenza;

    setUpAll(() async {
      admin = PcDiProva('PC-UTENZE-A');
      altro = PcDiProva('PC-UTENZE-B');
      await admin.entra(nomeAmministratore);
    });
    tearDownAll(() {
      admin.chiudi();
      altro.chiudi();
    });

    test('creazione, codice e primo accesso da un altro PC', () async {
      utenza = await creaUtenza(admin);
      final creata = await leggiUtenza(admin, utenza.id);
      expect(creata.stato(DateTime.now()), StatoUtenza.inAttesaPrimoAccesso);

      await attiva(admin, altro, utenza);

      expect(altro.sessione!.ruolo, Ruolo.livello2);
      final attivata = await leggiUtenza(admin, utenza.id);
      expect(attivata.stato(DateTime.now()), StatoUtenza.attiva);
    });

    test('LIVELLO_2: utenze e registro negati, la sessione resta', () async {
      await erroreDi(altro.utenze.elenca(), 'PERMESSO_NEGATO');
      await erroreDi(
        altro.registro.elenca(const FiltriRegistro()),
        'PERMESSO_NEGATO',
      );

      expect(altro.sessione, isNotNull);
    });

    test('la stessa operazione ripetuta non crea un doppione', () async {
      final operazione = admin.operazione();
      final cognome = 'Ripetuta${sigla()}';
      Future<String> crea() async => (await admin.utenze.crea(
        operazione,
        nome: 'Prova',
        cognome: cognome,
        ruolo: Ruolo.livello3,
      )).id;

      expect(await crea(), await crea());
      final elenco = await admin.utenze.elenca();
      expect(elenco.where((u) => u.cognome == cognome), hasLength(1));
    });

    test(
      'modifica; con una versione vecchia il client deve rileggere',
      () async {
        final letta = await leggiUtenza(admin, utenza.id);
        Future<bool> modifica(String cognome) async =>
            (await admin.utenze.modifica(
              admin.operazione(),
              id: utenza.id,
              versione: letta.versione,
              cognome: cognome,
            )).richiedeRilettura(letta.versione);

        expect(await modifica('Prima${sigla()}'), isFalse);
        // Stesso campo, versione superata: passa, ma resta un conflitto.
        expect(await modifica('Seconda${sigla()}'), isTrue);
      },
    );

    test('una versione che il Server non ha: la finestra si chiude e si '
        'rilegge', () async {
      final invio = InvioScrittura(
        admin.operazione,
        messaggioModificato: 'riga cambiata',
      );

      final risposta = await invio.invia(
        (operazione, _) => admin.utenze.modifica(
          operazione,
          id: utenza.id,
          versione: 999,
          cognome: 'Mai${sigla()}',
        ),
      );

      expect(risposta, isNull);
      expect(invio.conflitto, 'riga cambiata');
    });

    test('reimpostare la password chiude la sessione dell\'altro PC', () async {
      final letta = await leggiUtenza(admin, utenza.id);
      await admin.utenze.reimpostaPassword(
        admin.operazione(),
        id: utenza.id,
        versione: letta.versione,
      );

      await erroreDi(altro.utenze.elenca(), 'NON_AUTENTICATO');

      expect(altro.sessione, isNull);
      expect(altro.motivoFineSessione, isNotEmpty);
      await attiva(admin, altro, utenza);
    });

    test('disattivata esce e non rientra; riattivata rifà il primo '
        'accesso', () async {
      var letta = await leggiUtenza(admin, utenza.id);
      await admin.utenze.disattiva(
        admin.operazione(),
        id: utenza.id,
        versione: letta.versione,
      );
      await erroreDi(altro.utenze.elenca(), 'NON_AUTENTICATO');
      expect(altro.sessione, isNull);
      await altro.accesso.accedi(
        nomeUtente: utenza.nomeUtente,
        password: passwordDiProva,
      );
      expect(altro.codiceErroreAccesso, 'UTENZA_DISATTIVATA');
      expect(altro.sessione, isNull);

      letta = await leggiUtenza(admin, utenza.id);
      expect(letta.stato(DateTime.now()), StatoUtenza.disattivata);
      await admin.utenze.riattiva(
        admin.operazione(),
        id: utenza.id,
        versione: letta.versione,
      );
      final riattivata = await leggiUtenza(admin, utenza.id);
      expect(
        riattivata.stato(DateTime.now()),
        StatoUtenza.inAttesaPrimoAccesso,
      );
      await attiva(admin, altro, utenza);
    });
  });
}

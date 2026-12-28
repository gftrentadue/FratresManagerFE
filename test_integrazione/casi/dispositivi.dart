/// I PC (P10), con il lavoro in sospeso di un PC di sede.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/invio_scrittura.dart';
import 'package:fratres_manager/core/api/operazione.dart';
import 'package:fratres_manager/core/api/servizio_scrittura.dart';
import 'package:fratres_manager/features/dispositivi/dominio/pc.dart';

import '../ambiente.dart';

void proveDispositivi() {
  group('dispositivi', () {
    late PcDiProva admin;
    late PcDiProva sala;
    late ({String id, String nomeUtente}) utenza;

    setUpAll(() async {
      admin = PcDiProva('PC-DISPOSITIVI-A');
      sala = PcDiProva('PC-DISPOSITIVI-B');
      await admin.entra(nomeAmministratore);
      utenza = await creaUtenza(admin);
      await attiva(admin, sala, utenza);
    });
    tearDownAll(() {
      admin.chiudi();
      sala.chiudi();
    });

    Future<Pc> leggi(PcDiProva pc) async =>
        (await admin.dispositivi.elenca()).singleWhere((p) => p.eIlPc(pc.id));

    /// Una scrittura come la fa la finestra, che può chiedere conferma.
    InvioScrittura invio() =>
        InvioScrittura(admin.operazione, messaggioModificato: 'riga cambiata');

    test('i PC si annotano al primo accesso', () async {
      final pc = await leggi(sala);

      expect(pc.nome, sala.nome);
      expect(pc.annotatoDa, contains(utenza.nomeUtente));
      expect(pc.sede, isFalse);
      expect(pc.revocato, isFalse);
      expect((await leggi(admin)).ultimoUso, isNotNull);
    });

    test('rinomina e segno «sede»', () async {
      var pc = await leggi(sala);
      final rinominato = await admin.dispositivi.rinomina(
        admin.operazione(),
        id: pc.id,
        versione: pc.versione,
        nome: 'PC-SALA-PROVA',
      );
      expect(rinominato.richiedeRilettura(pc.versione), isFalse);

      pc = await leggi(sala);
      await admin.dispositivi.impostaSede(
        admin.operazione(),
        id: pc.id,
        versione: pc.versione,
        sede: true,
      );

      pc = await leggi(sala);
      expect(pc.nome, 'PC-SALA-PROVA');
      expect(pc.sede, isTrue);
    });

    test('il PC che si sta usando non si revoca', () async {
      final pc = await leggi(admin);

      await erroreDi(
        admin.dispositivi.revoca(
          admin.operazione(),
          id: pc.id,
          versione: pc.versione,
        ),
        'OPERAZIONE_SU_PC_IN_USO',
      );
    });

    test('con lavoro in sospeso il Server chiede conferma, e «Procedi '
        'comunque» riesce con la stessa operazione', () async {
      // Il battito di un PC di sede: il client lo manderà da FE-5.
      await sala.client.chiedi(
        'PUT',
        '/dispositivi/mio/coda',
        corpo: {
          'in_attesa': 2,
          'per_utente': {sala.sessione!.id: 2},
          'fine_lavoro': false,
        },
        converti: (_) {},
      );
      final pc = await leggi(sala);
      const atteso = 'PC: PC-SALA-PROVA, operazioni da inviare: 2';

      final togliSede = invio();
      await togliSede.invia(
        (operazione, conferma) => admin.dispositivi.impostaSede(
          operazione,
          id: pc.id,
          versione: pc.versione,
          sede: false,
          confermaLavoroInSospeso: conferma,
        ),
      );
      expect(togliSede.lavoroInSospeso?.riepilogo, contains(atteso));

      final utente = await leggiUtenza(admin, utenza.id);
      final disattiva = invio();
      await disattiva.invia(
        (operazione, conferma) => admin.utenze.disattiva(
          operazione,
          id: utente.id,
          versione: utente.versione,
          confermaLavoroInSospeso: conferma,
        ),
      );
      expect(disattiva.lavoroInSospeso?.riepilogo, contains(atteso));

      final revoca = invio();
      final inviate = <String>[];
      Future<RispostaScrittura> revocaSala(
        Operazione operazione,
        bool conferma,
      ) {
        inviate.add(operazione.id);
        return admin.dispositivi.revoca(
          operazione,
          id: pc.id,
          versione: pc.versione,
          confermaLavoroInSospeso: conferma,
        );
      }

      expect(await revoca.invia(revocaSala), isNull);
      expect(revoca.lavoroInSospeso?.riepilogo, contains(atteso));
      expect(revoca.operazioneAperta, isTrue);

      expect(await revoca.invia(revocaSala, conferma: true), isNotNull);
      expect(inviate, [inviate.first, inviate.first]);
      expect((await leggi(sala)).revocato, isTrue);
    });

    test('il PC revocato perde la sessione e non rientra', () async {
      await erroreDi(sala.utenze.elenca(), 'DISPOSITIVO_REVOCATO');

      expect(sala.sessione, isNull);
      expect(sala.motivoFineSessione, isNotEmpty);
      await sala.accesso.accedi(
        nomeUtente: utenza.nomeUtente,
        password: passwordDiProva,
      );
      expect(sala.codiceErroreAccesso, 'DISPOSITIVO_REVOCATO');
      expect(sala.sessione, isNull);
    });

    test('revocarlo di nuovo dà un avviso', () async {
      final pc = await leggi(sala);

      final risposta = await admin.dispositivi.revoca(
        admin.operazione(),
        id: pc.id,
        versione: pc.versione,
      );

      expect(risposta.avviso?.codice, 'PC_GIA_REVOCATO');
    });

    test('riammesso torna attivo, senza «sede», e rientra', () async {
      final pc = await leggi(sala);
      await admin.dispositivi.riammetti(
        admin.operazione(),
        id: pc.id,
        versione: pc.versione,
      );

      final riammesso = await leggi(sala);
      expect(riammesso.revocato, isFalse);
      expect(riammesso.sede, isFalse);
      await sala.entra(utenza.nomeUtente);
    });
  });
}

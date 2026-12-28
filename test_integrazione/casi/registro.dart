/// Il registro delle modifiche (P10-bis). Va dopo le altre prove: legge anche
/// quello che hanno scritto loro.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/features/registro/dati/repository_registro.dart';
import 'package:fratres_manager/features/registro/dominio/filtri_registro.dart';
import 'package:fratres_manager/features/registro/dominio/operazioni_registro.dart';
import 'package:fratres_manager/features/registro/dominio/tabelle_registro.dart';
import 'package:fratres_manager/features/registro/dominio/voce_registro.dart';

import '../ambiente.dart';

void proveRegistro() {
  group('registro', () {
    late PcDiProva admin;

    setUpAll(() async {
      admin = PcDiProva('PC-REGISTRO');
      await admin.entra(nomeAmministratore);
    });
    tearDownAll(() => admin.chiudi());

    Future<List<VoceRegistro>> leggi([
      FiltriRegistro filtri = const FiltriRegistro(),
    ]) => admin.registro.elenca(filtri);

    test('la storia di una riga: tabella e id dopo una modifica', () async {
      final utenza = await creaUtenza(admin);
      final letta = await leggiUtenza(admin, utenza.id);
      await admin.utenze.modifica(
        admin.operazione(),
        id: utenza.id,
        versione: letta.versione,
        cognome: 'Cambiata${sigla()}',
      );

      final voci = await leggi(
        FiltriRegistro.riga(tabella: 'utente', id: utenza.id),
      );

      expect(voci.map((v) => v.operazione), ['MODIFICA', 'CREAZIONE']);
      expect(voci.every((v) => v.riga?.id == utenza.id), isTrue);
      expect(campiVoce(voci.first).map((c) => c.nome), contains('cognome'));
      expect(voci.first.nomeUtenteAutore, nomeAmministratore);
      expect(voci.first.pc, admin.nome);
    });

    test('pagine di $vociPerPagina voci con «prima_di»', () async {
      // Voci in più, per essere certi di avere due pagine.
      final pc = (await admin.dispositivi.elenca()).singleWhere(
        (p) => p.eIlPc(admin.id),
      );
      var versione = pc.versione;
      for (var i = 0; i <= vociPerPagina; i++) {
        versione = (await admin.dispositivi.rinomina(
          admin.operazione(),
          id: pc.id,
          versione: versione,
          nome: 'PC-REGISTRO-$i',
        )).versione;
      }

      final prima = await leggi();
      final seconda = await admin.registro.elenca(
        const FiltriRegistro(),
        primaDi: prima.last.id,
      );

      expect(prima, hasLength(vociPerPagina));
      expect(seconda, isNotEmpty);
      expect(seconda.every((v) => v.id < prima.last.id), isTrue);
    });

    test('«dal» e «al» per giorni, con il fuso', () async {
      final oggi = DateTime.now();
      final ieri = DateTime(oggi.year, oggi.month, oggi.day - 1);
      final domani = DateTime(oggi.year, oggi.month, oggi.day + 1);

      expect(await leggi(FiltriRegistro(dal: oggi, al: oggi)), isNotEmpty);
      expect(await leggi(FiltriRegistro(al: ieri)), isEmpty);
      expect(await leggi(FiltriRegistro(dal: domani)), isEmpty);
    });

    test('filtri per autore e per operazione', () async {
      final autori = await admin.registro.autori();
      expect(autori.map((a) => a.id), contains(admin.sessione!.id));

      final mie = await leggi(FiltriRegistro(idAutore: admin.sessione!.id));
      expect(mie, isNotEmpty);
      expect(
        mie.every((v) => v.nomeUtenteAutore == nomeAmministratore),
        isTrue,
      );

      for (final operazione in ['ACCESSO_FALLITO', operazioneConflitto]) {
        final voci = await leggi(
          const FiltriRegistro().conOperazione(operazione),
        );
        expect(voci, isNotEmpty, reason: operazione);
        expect(voci.every((v) => v.operazione == operazione), isTrue);
      }
    });

    test(
      'il client conosce tutte le operazioni e le tabelle scritte',
      () async {
        final voci = <VoceRegistro>[];
        var pagina = await leggi();
        while (pagina.isNotEmpty) {
          voci.addAll(pagina);
          pagina = await admin.registro.elenca(
            const FiltriRegistro(),
            primaDi: pagina.last.id,
          );
        }

        final operazioni = {for (final v in voci) v.operazione};
        final tabelle = {for (final v in voci) ?v.tabella};
        expect(operazioni.difference(operazioniRegistro.keys.toSet()), isEmpty);
        expect(tabelle.difference(tabelleRegistro.keys.toSet()), isEmpty);
      },
    );
  });
}

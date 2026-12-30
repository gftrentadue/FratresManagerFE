import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:fratres_manager/core/tema/colori.dart';
import 'package:fratres_manager/features/dispositivi/dominio/pc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import '../accesso/prova_app.dart';
import 'dati_prova.dart';

const _idSala = '22222222-0000-4000-8000-000000000002';
const _idVecchio = '22222222-0000-4000-8000-000000000003';
const _revocato = '2026-12-10T12:00:00+01:00';

const _modificato =
    'Il PC era stato modificato da un altro operatore: controlla i dati.';

/// Il PC che si sta usando: il suo id è quello di `X-Dispositivo`.
Map<String, Object?> _questo() =>
    pcJson(id: dispositivoDiProva, nome: 'PC-SEGRETERIA', sede: true);

Map<String, Object?> _sala({bool sede = false, String nome = 'PC-SALA'}) =>
    pcJson(id: _idSala, nome: nome, sede: sede, ultimoUso: null);

Map<String, Object?> _vecchio() =>
    pcJson(id: _idVecchio, nome: 'PC-VECCHIO', revocatoIl: _revocato);

List<Map<String, Object?>> _elencoBase({bool sedeSala = false}) => [
  _sala(sede: sedeSala),
  _questo(),
  _vecchio(),
];

Map<String, Object?> _fatto({
  int versione = 4,
  String? avviso,
  String testo = 'Avviso di prova.',
}) => {
  'id': _idSala,
  'versione': versione,
  if (avviso != null) 'avviso': {'codice': avviso, 'messaggio': testo},
};

const _patch = 'PATCH /dispositivi/$_idSala';
const _revoca = 'POST /dispositivi/$_idSala/revoca';
const _riammissione = 'POST /dispositivi/$_idVecchio/riammissione';

Future<(ProviderContainer, ServerPerPercorso)> _entra(
  WidgetTester tester, {
  String ruolo = 'AMMINISTRATORE_SISTEMA',
  int scala = 100,
  List<Esito>? letture,
  List<Object?>? elenco,
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    'POST /accesso': [
      Risponde.json(rispostaAccesso(ruolo: ruolo, scalaTesto: scala)),
    ],
    'GET /dispositivi':
        letture ??
        // Ogni rilettura dà lo stesso elenco.
        List.filled(4, Risponde.json(elenco ?? _elencoBase())),
    ...altri,
  });
  final c = await apriApp(tester, server);
  await accediDalModulo(tester);
  c.read(routerProvider).go(percorsoDispositivi);
  await lascia(tester);
  return (c, server);
}

Finder _pulsante(String testo) => find.widgetWithText(OutlinedButton, testo);
Finder _principale(String testo) => find.widgetWithText(FilledButton, testo);
Finder _annulla() => find.widgetWithText(TextButton, 'Annulla');
Finder _campoNome() => find.widgetWithText(TextFormField, 'Nome del PC');

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.ensureVisible(cosa);
  await tester.pump();
  await tester.tap(cosa);
  await lascia(tester);
}

Future<void> _apriRiga(WidgetTester tester, String nome) =>
    _tocca(tester, find.text(nome));

bool _abilitato(WidgetTester tester, Finder pulsante) =>
    tester.widget<ButtonStyleButton>(pulsante).onPressed != null;

Set<String?> _operazioni(ServerPerPercorso server, String chiave) => {
  for (final r in server.richiesteA(chiave)) r.intestazione('X-Operazione'),
};

void main() {
  group('elenco (DFE-61)', () {
    testWidgets('colonne, «(questo PC)», «sede», stato e ultimo uso', (
      tester,
    ) async {
      await _entra(tester);

      for (final titolo in ['Nome', 'Sede', 'Stato', 'Ultimo uso']) {
        expect(find.text(titolo), findsOneWidget);
      }
      expect(find.text('PC-SEGRETERIA (questo PC)'), findsOneWidget);
      expect(find.text('PC-SALA'), findsOneWidget);
      expect(find.textContaining('Revocato il'), findsOneWidget);
      expect(find.text('Attivo'), findsNWidgets(2));
      expect(find.text('Sì'), findsOneWidget);
      expect(find.text('No'), findsNWidgets(2));
      expect(find.text('Mai'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('i revocati sono in grigio, gli altri no', (tester) async {
      await _entra(tester);

      Color? colore(String testo) =>
          tester.widget<Text>(find.text(testo)).style?.color;
      expect(colore('PC-VECCHIO'), coloreRigaSpenta);
      expect(colore('PC-SALA'), isNot(coloreRigaSpenta));
    });

    testWidgets('Invio sulla riga con il fuoco apre la finestra', (
      tester,
    ) async {
      await _entra(tester);

      Focus.of(tester.element(find.text('PC-SALA'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await lascia(tester);

      expect(find.text('Annotato da'), findsOneWidget);
    });

    testWidgets('un elenco vuoto lo dice', (tester) async {
      await _entra(tester, elenco: const []);
      expect(find.text('Nessun PC da mostrare.'), findsOneWidget);
    });

    testWidgets('lettura fallita: «Riprova»; dopo, «Aggiorna» fallito non '
        'svuota l\'elenco', (tester) async {
      await _entra(
        tester,
        letture: [
          Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
          Risponde.json(_elencoBase()),
          Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE'),
        ],
      );
      expect(find.text('Messaggio di prova.'), findsOneWidget);

      await _tocca(tester, _pulsante('Riprova'));
      expect(find.text('PC-SALA'), findsOneWidget);
      expect(find.text('Messaggio di prova.'), findsNothing);

      await _tocca(tester, find.text('Aggiorna'));
      expect(find.text('Messaggio di prova.'), findsOneWidget);
      expect(find.text('PC-SALA'), findsOneWidget);
    });

    testWidgets('LIVELLO_1 non apre la pagina né legge i PC', (tester) async {
      final (_, server) = await _entra(tester, ruolo: 'LIVELLO_1');

      expect(find.text('PC-SALA'), findsNothing);
      expect(server.richiesteA('GET /dispositivi'), isEmpty);
    });
  });

  group('finestra «PC» (DFE-62)', () {
    testWidgets('un altro PC attivo: dati e tre azioni', (tester) async {
      await _entra(tester);
      await _apriRiga(tester, 'PC-SALA');

      expect(find.text('Rossi Mario (mario.rossi)'), findsOneWidget);
      expect(find.text('Annotato il'), findsOneWidget);
      expect(_abilitato(tester, _principale('Rinomina')), isTrue);
      expect(_abilitato(tester, _pulsante('Metti «sede»')), isTrue);
      expect(_abilitato(tester, _pulsante('Revoca')), isTrue);
      expect(_pulsante('Riammetti'), findsNothing);
    });

    testWidgets('il PC in uso: «Revoca» spenta con la ragione', (tester) async {
      await _entra(tester);
      await _apriRiga(tester, 'PC-SEGRETERIA (questo PC)');

      expect(_abilitato(tester, _pulsante('Togli «sede»')), isTrue);
      expect(_abilitato(tester, _pulsante('Revoca')), isFalse);
      expect(find.text(notaPcInUso), findsOneWidget);
    });

    testWidgets('un PC revocato: «sede» spenta, «Riammetti» al posto di '
        '«Revoca»', (tester) async {
      await _entra(tester);
      await _apriRiga(tester, 'PC-VECCHIO');

      expect(_abilitato(tester, _principale('Rinomina')), isTrue);
      expect(_abilitato(tester, _pulsante('Metti «sede»')), isFalse);
      expect(find.text(notaPcRevocato), findsOneWidget);
      expect(_abilitato(tester, _pulsante('Riammetti')), isTrue);
      expect(_pulsante('Revoca'), findsNothing);
    });
  });

  group('rinomina', () {
    testWidgets('«Salva» si accende se il nome cambia; si invia solo il nome', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _patch: [Risponde.json(_fatto())],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _principale('Rinomina'));

      expect(_abilitato(tester, _principale('Salva')), isFalse);
      await scrivi(tester, _campoNome(), '  PC-AMBULATORIO ');
      await _tocca(tester, _principale('Salva'));

      final r = server.richiesteA(_patch).single;
      expect(r.corpo, containsPair('nome', 'PC-AMBULATORIO'));
      expect(r.corpo, containsPair('versione', 3));
      expect(r.corpo, isNot(contains('sede')));
      expect(r.corpo, isNot(contains('conferma_lavoro_in_sospeso')));
      expect(find.text('Nome del PC modificato.'), findsOneWidget);
      expect(server.richiesteA('GET /dispositivi'), hasLength(2));
    });

    testWidgets('salvato con la domanda di chiusura aperta: si chiudono la '
        'finestra del nome e la domanda (DFE-70, DFE-71)', (tester) async {
      final attesa = Completer<Esito>();
      await _entra(
        tester,
        altri: {
          _patch: [Attende(attesa.future)],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _principale('Rinomina'));
      await scrivi(tester, _campoNome(), 'PC-AMBULATORIO');
      await _tocca(tester, _principale('Salva'));
      AppExitResponse? risposta;
      unawaited(
        WidgetsBinding.instance.handleRequestAppExit().then(
          (r) => risposta = r,
        ),
      );
      await lascia(tester);
      expect(find.text('C\'è un\'operazione in corso'), findsOneWidget);

      attesa.complete(Risponde.json(_fatto()));
      await lascia(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Rinomina il PC'), findsNothing);
      expect(find.text('C\'è un\'operazione in corso'), findsNothing);
      expect(risposta, AppExitResponse.cancel);
      expect(find.text('Nome del PC modificato.'), findsOneWidget);
    });
    for (final (caso, nome, titolo) in [
      ('invariato', 'PC-SALA', 'Chiudere Fratres Manager?'),
      ('cambiato', 'PC-AMBULATORIO', 'Abbandonare le modifiche?'),
    ]) {
      testWidgets('la «X» con il nome $caso: «$titolo» (DFE-94)', (
        tester,
      ) async {
        await _entra(tester);
        await _apriRiga(tester, 'PC-SALA');
        await _tocca(tester, _principale('Rinomina'));
        await scrivi(tester, _campoNome(), nome);

        final risposta = WidgetsBinding.instance.handleRequestAppExit();
        await lascia(tester);
        expect(find.text(titolo), findsOneWidget);
        await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));

        expect(await risposta, AppExitResponse.cancel);
        expect(find.text('Rinomina il PC'), findsOneWidget);
      });
    }

    testWidgets('la «X» dopo un esito incerto lo dice (DFE-94)', (
      tester,
    ) async {
      await _entra(
        tester,
        altri: {_patch: List.filled(3, Fallisce.connessione())},
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _principale('Rinomina'));
      await scrivi(tester, _campoNome(), 'PC-AMBULATORIO');
      await _tocca(tester, _principale('Salva'));
      await avanza(tester, const Duration(seconds: 5));
      expect(_principale('Riprova'), findsOneWidget);

      final risposta = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);
      expect(
        find.text('Non so se la modifica è stata registrata'),
        findsOneWidget,
      );
      await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));
      expect(await risposta, AppExitResponse.cancel);
    });

    testWidgets('un nome vuoto non parte', (tester) async {
      final (_, server) = await _entra(tester);
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _principale('Rinomina'));
      await scrivi(tester, _campoNome(), '   ');
      await _tocca(tester, _principale('Salva'));

      expect(find.text('Scrivi il nome del PC.'), findsOneWidget);
      expect(server.richiesteA(_patch), isEmpty);
    });

    testWidgets('rete caduta: «Riprova» riusa la stessa operazione', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _patch: [
            Fallisce.connessione(),
            Fallisce.connessione(),
            Fallisce.connessione(),
            Risponde.json(_fatto()),
          ],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _principale('Rinomina'));
      await scrivi(tester, _campoNome(), 'PC-AMBULATORIO');
      await _tocca(tester, _principale('Salva'));
      await avanza(tester, const Duration(seconds: 5));

      expect(find.textContaining('senza duplicarla'), findsOneWidget);
      await _tocca(tester, _principale('Riprova'));

      expect(server.richiesteA(_patch), hasLength(4));
      expect(_operazioni(server, _patch), hasLength(1));
      expect(find.text('Nome del PC modificato.'), findsOneWidget);
    });
  });

  group('conferme (DFE-63)', () {
    testWidgets('metti «sede»: dice della copia dei dati e invia il segno', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _patch: [Risponde.json(_fatto())],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Metti «sede»'));

      expect(find.text('Mettere «sede» al PC «PC-SALA»?'), findsOneWidget);
      expect(find.textContaining('anche sanitari'), findsOneWidget);
      expect(server.richiesteA(_patch), isEmpty);

      await _tocca(tester, _principale('Conferma'));

      final r = server.richiesteA(_patch).single;
      expect(r.corpo, containsPair('sede', true));
      expect(r.corpo, isNot(contains('conferma_lavoro_in_sospeso')));
      expect(find.text('«Sede» messa al PC.'), findsOneWidget);
      expect(server.richiesteA('GET /dispositivi'), hasLength(2));
    });

    testWidgets('togli «sede»: con LAVORO_IN_SOSPESO «Procedi comunque» usa la '
        'stessa operazione e la conferma', (tester) async {
      final (_, server) = await _entra(
        tester,
        elenco: _elencoBase(sedeSala: true),
        altri: {
          _patch: [
            Risponde.errore(
              409,
              'LAVORO_IN_SOSPESO',
              messaggio: 'Questo PC ha operazioni non inviate.',
              dettagli: [
                {'dispositivo': 'PC-SALA', 'operazioni': 2, 'silenzioso': true},
              ],
            ),
            Risponde.json(_fatto()),
          ],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Togli «sede»'));
      await _tocca(tester, _principale('Conferma'));

      expect(
        find.textContaining('PC: PC-SALA, operazioni da inviare: 2'),
        findsOneWidget,
      );
      expect(find.textContaining('da più di 5 minuti'), findsOneWidget);

      await _tocca(tester, _principale('Procedi comunque'));

      final inviate = server.richiesteA(_patch);
      expect(inviate, hasLength(2));
      expect(
        inviate.first.corpo,
        containsPair('conferma_lavoro_in_sospeso', false),
      );
      expect(
        inviate.last.corpo,
        containsPair('conferma_lavoro_in_sospeso', true),
      );
      expect(_operazioni(server, _patch), hasLength(1));
      expect(find.text('«Sede» tolta al PC.'), findsOneWidget);
    });

    testWidgets('revoca: conseguenze, LAVORO_IN_SOSPESO e «Annulla»', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _revoca: [
            Risponde.errore(
              409,
              'LAVORO_IN_SOSPESO',
              messaggio: 'Lavoro in sospeso.',
            ),
          ],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Revoca'));

      expect(find.text('Revocare il PC «PC-SALA»?'), findsOneWidget);
      expect(find.textContaining('non si può più accedere'), findsOneWidget);

      await _tocca(tester, _principale('Conferma'));
      expect(_principale('Procedi comunque'), findsOneWidget);
      await _tocca(tester, _annulla());

      expect(find.text('Revocare il PC «PC-SALA»?'), findsNothing);
      expect(server.richiesteA(_revoca), hasLength(1));
    });

    testWidgets('revoca: «Procedi comunque» con la stessa operazione e la '
        'conferma', (tester) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _revoca: [
            Risponde.errore(409, 'LAVORO_IN_SOSPESO'),
            Risponde.json(_fatto()),
          ],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Revoca'));
      await _tocca(tester, _principale('Conferma'));
      await _tocca(tester, _principale('Procedi comunque'));

      expect(
        [
          for (final r in server.richiesteA(_revoca))
            (r.corpo! as Map)['conferma_lavoro_in_sospeso'],
        ],
        [false, true],
      );
      expect(_operazioni(server, _revoca), hasLength(1));
      expect(find.text('PC revocato.'), findsOneWidget);
    });

    testWidgets('riammissione: senza conferma del lavoro in sospeso', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _riammissione: [Risponde.json(_fatto())],
        },
      );
      await _apriRiga(tester, 'PC-VECCHIO');
      await _tocca(tester, _pulsante('Riammetti'));
      expect(find.textContaining('senza il segno «sede»'), findsOneWidget);
      await _tocca(tester, _principale('Conferma'));

      expect(
        server.richiesteA(_riammissione).single.corpo,
        isNot(contains('conferma_lavoro_in_sospeso')),
      );
      expect(find.text('PC riammesso.'), findsOneWidget);
    });
  });

  group('esiti e conflitti (DFE-63)', () {
    // La versione uguale: nessuno ha cambiato altro. Quella più avanti di uno:
    // l'elenco era vecchio e l'altro operatore l'aveva già revocato.
    for (final versione in [3, 4]) {
      testWidgets('PC_GIA_REVOCATO con versione $versione: si vede solo '
          'l\'avviso', (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            _revoca: [
              Risponde.json(
                _fatto(
                  versione: versione,
                  avviso: 'PC_GIA_REVOCATO',
                  testo: 'Questo PC è già revocato.',
                ),
              ),
            ],
          },
        );
        await _apriRiga(tester, 'PC-SALA');
        await _tocca(tester, _pulsante('Revoca'));
        await _tocca(tester, _principale('Conferma'));

        expect(find.text('Questo PC è già revocato.'), findsOneWidget);
        expect(find.text('PC revocato.'), findsNothing);
        expect(find.text(_modificato), findsNothing);
        expect(server.richiesteA('GET /dispositivi'), hasLength(2));
      });
    }

    testWidgets('PC_NON_REVOCATO: si vede solo l\'avviso', (tester) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _riammissione: [
            Risponde.json(
              _fatto(
                versione: 3,
                avviso: 'PC_NON_REVOCATO',
                testo: 'Questo PC non è revocato.',
              ),
            ),
          ],
        },
      );
      await _apriRiga(tester, 'PC-VECCHIO');
      await _tocca(tester, _pulsante('Riammetti'));
      await _tocca(tester, _principale('Conferma'));

      expect(find.text('Questo PC non è revocato.'), findsOneWidget);
      expect(find.text('PC riammesso.'), findsNothing);
      expect(find.text(_modificato), findsNothing);
      expect(server.richiesteA('GET /dispositivi'), hasLength(2));
    });

    testWidgets('una versione inattesa senza avviso: fatto, e da controllare', (
      tester,
    ) async {
      await _entra(
        tester,
        altri: {
          _revoca: [Risponde.json(_fatto(versione: 7))],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Revoca'));
      await _tocca(tester, _principale('Conferma'));

      expect(find.text('PC revocato.'), findsOneWidget);
      expect(find.text(_modificato), findsOneWidget);
    });

    for (final (codice, stato, testo) in [
      ('PC_REVOCATO', 409, 'Questo PC è revocato: prima va riammesso.'),
      ('NON_TROVATO', 404, 'Questo PC non c\'è più.'),
    ]) {
      testWidgets('$codice: chiude, rilegge e dice il messaggio del Server', (
        tester,
      ) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            _patch: [Risponde.errore(stato, codice, messaggio: testo)],
          },
        );
        await _apriRiga(tester, 'PC-SALA');
        await _tocca(tester, _pulsante('Metti «sede»'));
        await _tocca(tester, _principale('Conferma'));

        expect(find.text('Mettere «sede» al PC «PC-SALA»?'), findsNothing);
        expect(find.text(testo), findsOneWidget);
        expect(server.richiesteA('GET /dispositivi'), hasLength(2));
      });
    }

    testWidgets('VERSIONE_NON_VALIDA: chiude, rilegge e avvisa', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          _patch: [Risponde.errore(422, 'VERSIONE_NON_VALIDA')],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _principale('Rinomina'));
      await scrivi(tester, _campoNome(), 'PC-AMBULATORIO');
      await _tocca(tester, _principale('Salva'));

      expect(find.text('Rinomina il PC'), findsNothing);
      expect(find.text(_modificato), findsOneWidget);
      expect(server.richiesteA('GET /dispositivi'), hasLength(2));
    });

    testWidgets('OPERAZIONE_SU_PC_IN_USO resta nella finestra', (tester) async {
      await _entra(
        tester,
        altri: {
          _revoca: [
            Risponde.errore(
              403,
              'OPERAZIONE_SU_PC_IN_USO',
              messaggio: 'Il PC che si sta usando va revocato da un altro PC.',
            ),
          ],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Revoca'));
      await _tocca(tester, _principale('Conferma'));

      expect(find.text('Revocare il PC «PC-SALA»?'), findsOneWidget);
      expect(find.text(notaPcInUso), findsOneWidget);
    });

    testWidgets('esito incerto e «Annulla»: rilegge e dice di controllare', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {_revoca: List.filled(3, Fallisce.connessione())},
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Revoca'));
      await _tocca(tester, _principale('Conferma'));
      await avanza(tester, const Duration(seconds: 5));
      await _tocca(tester, _annulla());

      expect(
        find.textContaining('Non so se l\'operazione è stata registrata'),
        findsOneWidget,
      );
      expect(server.richiesteA('GET /dispositivi'), hasLength(2));
    });

    testWidgets('sessione chiusa dal Server: la finestra si chiude', (
      tester,
    ) async {
      final (c, _) = await _entra(
        tester,
        altri: {
          _revoca: [Risponde.errore(401, 'NON_AUTENTICATO')],
        },
      );
      await _apriRiga(tester, 'PC-SALA');
      await _tocca(tester, _pulsante('Revoca'));
      await _tocca(tester, _principale('Conferma'));

      expect(c.read(sessioneProvider), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(pulsanteAccedi(), findsOneWidget);
    });
  });

  group('a 150 % in 1280×720 (RNF-13) senza overflow', () {
    final nomeLungo = 'PC-${'SALA-PRELIEVI ' * 7}'.substring(0, 100);

    testWidgets('elenco, finestra «PC», rinomina e conferma con lavoro in '
        'sospeso', (tester) async {
      await _entra(
        tester,
        scala: 150,
        elenco: [
          _sala(sede: true, nome: nomeLungo),
          _questo(),
          _vecchio(),
        ],
        altri: {
          _revoca: [
            Risponde.errore(
              409,
              'LAVORO_IN_SOSPESO',
              messaggio:
                  'Questo PC ha operazioni non ancora inviate al Server, o non '
                  'risponde da qualche minuto. Revocandolo il suo lavoro senza '
                  'rete va perso.',
              dettagli: [
                {
                  'dispositivo': nomeLungo,
                  'operazioni': 12,
                  'silenzioso': true,
                },
              ],
            ),
          ],
        },
      );
      expect(tester.takeException(), isNull);

      await _apriRiga(tester, nomeLungo);
      expect(tester.takeException(), isNull);

      await _tocca(tester, _principale('Rinomina'));
      expect(tester.takeException(), isNull);
      await _tocca(tester, _annulla());

      await _apriRiga(tester, nomeLungo);
      await _tocca(tester, _pulsante('Revoca'));
      await _tocca(tester, _principale('Conferma'));
      expect(_principale('Procedi comunque'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('la finestra del PC in uso, con la ragione', (tester) async {
      await _entra(tester, scala: 150);
      await _apriRiga(tester, 'PC-SEGRETERIA (questo PC)');

      expect(find.text(notaPcInUso), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/interfaccia/riquadro_messaggio.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:fratres_manager/core/tema/colori.dart';
import 'package:fratres_manager/features/utenze/dati/appunti_riservati.dart';
import 'package:fratres_manager/features/utenze/interfaccia/finestra_codice.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import '../accesso/prova_app.dart';
import 'dati_prova.dart';

const _idIo = '8b1e6a52-0c3d-4f7a-9e21-5d4c3b2a1f00';
const _idGiulia = '11111111-0000-4000-8000-000000000001';
const _idPaolo = '11111111-0000-4000-8000-000000000002';
const _idAnna = '11111111-0000-4000-8000-000000000003';
const _idAdmin = '11111111-0000-4000-8000-000000000004';
const _idNuova = '11111111-0000-4000-8000-000000000005';

Map<String, Object?> _io({String ruolo = 'LIVELLO_1'}) => utenzaJson(
  id: _idIo,
  nome: 'Mario',
  cognome: 'Rossi',
  nomeUtente: 'mario.rossi',
  ruolo: ruolo,
);

Map<String, Object?> _giulia({int versione = 3}) => utenzaJson(
  id: _idGiulia,
  nome: 'Giulia',
  cognome: 'Bianchi',
  nomeUtente: 'giulia.bianchi',
  versione: versione,
);

final _paolo = utenzaJson(
  id: _idPaolo,
  nome: 'Paolo',
  cognome: 'Verdi',
  nomeUtente: 'paolo.verdi',
  ruolo: 'LIVELLO_3',
  attivo: false,
);

final _anna = utenzaJson(
  id: _idAnna,
  nome: 'Anna',
  cognome: 'Neri',
  nomeUtente: 'anna.neri',
  devImpostare: true,
);

final _admin = utenzaJson(
  id: _idAdmin,
  nome: 'Carlo',
  cognome: 'Gialli',
  nomeUtente: 'carlo.gialli',
  ruolo: 'AMMINISTRATORE_SISTEMA',
);

List<Map<String, Object?>> _elencoBase({String ruolo = 'LIVELLO_1'}) => [
  _admin,
  utenzaJson(
    id: '11111111-0000-4000-8000-0000000000a1',
    nome: 'Luca',
    cognome: 'Blu',
    nomeUtente: 'luca.blu',
  ),
  _giulia(),
  _io(ruolo: ruolo),
  _anna,
  _paolo,
];

Future<(ProviderContainer, ServerPerPercorso)> _entra(
  WidgetTester tester, {
  String ruolo = 'LIVELLO_1',
  int scala = 100,
  List<Object?>? elenco,
  List<Object?> letture = const [],
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    'POST /accesso': [
      Risponde.json(rispostaAccesso(ruolo: ruolo, scalaTesto: scala)),
    ],
    'GET /utenti': [
      Risponde.json(elenco ?? _elencoBase(ruolo: ruolo)),
      for (final lettura in letture)
        lettura is Esito ? lettura : Risponde.json(lettura),
    ],
    ...altri,
  });
  final c = await apriApp(tester, server);
  await accediDalModulo(tester);
  // La pagina iniziale è «Donatori»: chi non ha la voce torna alla sua.
  c.read(routerProvider).go(percorsoUtenze);
  await lascia(tester);
  return (c, server);
}

Finder _pulsante(String testo) => find.widgetWithText(OutlinedButton, testo);
Finder _principale(String testo) => find.widgetWithText(FilledButton, testo);
Finder _campo(String etichetta) =>
    find.widgetWithText(TextFormField, etichetta);

/// Il menu del ruolo nella finestra di creazione e modifica.
Finder _menuRuolo() =>
    find.byWidgetPredicate((w) => w is DropdownButtonFormField);

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.ensureVisible(cosa);
  await tester.pump();
  await tester.tap(cosa);
  await lascia(tester);
}

Future<void> _apriRiga(WidgetTester tester, String cognomeNome) =>
    _tocca(tester, find.text(cognomeNome));

/// Sceglie il ruolo nella finestra di creazione (non ha un valore iniziale).
Future<void> _scegliRuolo(WidgetTester tester, String etichetta) async {
  await _tocca(tester, _menuRuolo());
  await _tocca(tester, find.text(etichetta).last);
}

bool _abilitato(WidgetTester tester, Finder pulsante) {
  final widget = tester.widget(pulsante);
  return switch (widget) {
    FilledButton(:final onPressed) => onPressed != null,
    OutlinedButton(:final onPressed) => onPressed != null,
    TextButton(:final onPressed) => onPressed != null,
    _ => throw StateError('Non è un pulsante.'),
  };
}

void main() {
  group('elenco (DFE-54)', () {
    testWidgets('mostra le colonne, lo stato di ogni riga e «(tu)»', (
      tester,
    ) async {
      await _entra(
        tester,
        elenco: [
          ..._elencoBase(),
          utenzaJson(
            id: '11111111-0000-4000-8000-0000000000a2',
            nome: 'Elena',
            cognome: 'Rosa',
            nomeUtente: 'elena.rosa',
            bloccatoFinoA: DateTime.now()
                .add(const Duration(hours: 2))
                .toUtc()
                .toIso8601String(),
          ),
        ],
      );

      for (final titolo in [
        'Cognome e nome',
        'Nome utente',
        'Ruolo',
        'Stato',
      ]) {
        expect(find.text(titolo), findsOneWidget);
      }
      expect(find.text('Bianchi Giulia'), findsOneWidget);
      expect(find.text('giulia.bianchi'), findsOneWidget);
      expect(find.text('Rossi Mario (tu)'), findsOneWidget);
      expect(find.text('Verdi Paolo'), findsOneWidget);
      expect(find.text('Disattivata'), findsOneWidget);
      expect(find.text('In attesa del primo accesso'), findsOneWidget);
      expect(find.textContaining('Bloccata fino alle'), findsOneWidget);
      expect(find.text('Amministratore di sistema'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Mostra le disattivate» nasconde le utenze disattivate', (
      tester,
    ) async {
      await _entra(tester);
      expect(find.text('Verdi Paolo'), findsOneWidget);

      await _tocca(tester, find.byType(Switch));

      expect(find.text('Verdi Paolo'), findsNothing);
      expect(find.text('Bianchi Giulia'), findsOneWidget);
    });

    testWidgets('«Cerca» filtra per nome, cognome e nome utente', (
      tester,
    ) async {
      await _entra(tester);

      await scrivi(tester, find.widgetWithText(TextField, 'Cerca'), 'GIULIA');
      expect(find.text('Bianchi Giulia'), findsOneWidget);
      expect(find.text('Verdi Paolo'), findsNothing);

      await scrivi(tester, find.widgetWithText(TextField, 'Cerca'), 'verdi');
      expect(find.text('Verdi Paolo'), findsOneWidget);
      expect(find.text('Bianchi Giulia'), findsNothing);

      await scrivi(tester, find.widgetWithText(TextField, 'Cerca'), 'luca.b');
      expect(find.text('Blu Luca'), findsOneWidget);

      await scrivi(tester, find.widgetWithText(TextField, 'Cerca'), 'zzz');
      expect(find.text('Nessuna utenza da mostrare.'), findsOneWidget);
    });

    testWidgets('una lettura fallita non svuota l\'ultimo elenco; «Riprova»', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        letture: [
          Risponde.errore(
            503,
            'DATABASE_NON_RAGGIUNGIBILE',
            messaggio: 'Database spento.',
          ),
          [_giulia()],
        ],
      );
      expect(find.text('Verdi Paolo'), findsOneWidget);

      await _tocca(tester, _pulsante('Aggiorna'));

      expect(find.text('Database spento.'), findsOneWidget);
      expect(find.text('Verdi Paolo'), findsOneWidget);

      await _tocca(tester, _pulsante('Riprova'));

      expect(find.text('Database spento.'), findsNothing);
      expect(find.text('Verdi Paolo'), findsNothing);
      expect(find.text('Bianchi Giulia'), findsOneWidget);
      expect(server.richiesteA('GET /utenti'), hasLength(3));
    });

    testWidgets('se la prima lettura fallisce c\'è il messaggio e «Riprova»', (
      tester,
    ) async {
      await _entra(
        tester,
        letture: const [],
        elenco: null,
        altri: {
          'GET /utenti': [
            Risponde.errore(
              503,
              'DATABASE_NON_RAGGIUNGIBILE',
              messaggio: 'Database spento.',
            ),
            Risponde.json([_giulia()]),
          ],
        },
      );

      expect(find.text('Database spento.'), findsOneWidget);
      expect(find.text('Cognome e nome'), findsNothing);

      await _tocca(tester, _pulsante('Riprova'));

      expect(find.text('Bianchi Giulia'), findsOneWidget);
    });
  });

  group('finestra «Utenza» (DFE-55)', () {
    testWidgets('un LIVELLO_1 su un\'utenza attiva: azioni e ragioni scritte', (
      tester,
    ) async {
      await _entra(tester);

      await _apriRiga(tester, 'Bianchi Giulia');

      expect(find.text('Utenza'), findsOneWidget);
      expect(_abilitato(tester, _principale('Modifica')), isTrue);
      expect(_abilitato(tester, _pulsante('Disattiva')), isTrue);
      expect(_abilitato(tester, _pulsante('Reimposta password')), isTrue);
      expect(_abilitato(tester, _pulsante('Riattiva')), isFalse);
      expect(_abilitato(tester, _pulsante('Genera codice')), isFalse);
      expect(find.text('L\'utenza è già attiva.'), findsOneWidget);
    });

    testWidgets(
      'utenza in attesa del primo accesso: si può generare il codice',
      (tester) async {
        await _entra(tester);
        await _apriRiga(tester, 'Neri Anna');
        expect(_abilitato(tester, _pulsante('Genera codice')), isTrue);
      },
    );

    testWidgets('utenza disattivata: solo modifica e riattiva', (tester) async {
      await _entra(tester);
      await _apriRiga(tester, 'Verdi Paolo');

      expect(_abilitato(tester, _pulsante('Riattiva')), isTrue);
      expect(_abilitato(tester, _pulsante('Disattiva')), isFalse);
      expect(_abilitato(tester, _pulsante('Reimposta password')), isFalse);
    });

    testWidgets('la propria utenza: solo modifica, con la nota', (
      tester,
    ) async {
      await _entra(tester);
      await _apriRiga(tester, 'Rossi Mario (tu)');

      expect(_abilitato(tester, _principale('Modifica')), isTrue);
      expect(_abilitato(tester, _pulsante('Disattiva')), isFalse);
      expect(_abilitato(tester, _pulsante('Reimposta password')), isFalse);
      expect(
        find.text(
          'Non si può fare su sé stessi: lo chiede a un altro responsabile.',
        ),
        findsWidgets,
      );
    });

    testWidgets('un LIVELLO_1 su un amministratore: nessuna azione', (
      tester,
    ) async {
      await _entra(tester);
      await _apriRiga(tester, 'Gialli Carlo');

      expect(
        find.text('Riservata all\'amministratore di sistema.'),
        findsWidgets,
      );
      expect(_abilitato(tester, _principale('Modifica')), isFalse);
      expect(_abilitato(tester, _pulsante('Disattiva')), isFalse);
    });

    testWidgets('un AMMINISTRATORE_SISTEMA gestisce un altro amministratore', (
      tester,
    ) async {
      await _entra(tester, ruolo: 'AMMINISTRATORE_SISTEMA');
      await _apriRiga(tester, 'Gialli Carlo');
      expect(_abilitato(tester, _principale('Modifica')), isTrue);
      expect(_abilitato(tester, _pulsante('Disattiva')), isTrue);
    });
  });

  group('creazione (DFE-56)', () {
    testWidgets('crea, rilegge, dice il nome utente e offre il codice', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        letture: [
          [
            ..._elencoBase(),
            utenzaJson(
              id: _idNuova,
              nome: 'Anna',
              cognome: 'Bruni',
              nomeUtente: 'anna.bruni',
              ruolo: 'LIVELLO_3',
              devImpostare: true,
              versione: 1,
            ),
          ],
        ],
        altri: {
          'POST /utenti': [
            Risponde.json(
              rispostaScritturaProva(id: _idNuova, versione: 1),
              stato: 201,
            ),
          ],
        },
      );

      await _tocca(
        tester,
        _pulsante('Nuova utenza').evaluate().isEmpty
            ? find.widgetWithText(FilledButton, 'Nuova utenza')
            : _pulsante('Nuova utenza'),
      );
      await scrivi(tester, _campo('Nome'), '  Anna ');
      await scrivi(tester, _campo('Cognome'), 'Bruni');
      await _tocca(tester, _menuRuolo());
      await _tocca(tester, find.text('Livello 3').last);
      await _tocca(tester, _principale('Crea utenza'));

      final r = server.richiesteA('POST /utenti').single;
      expect(r.corpo, containsPair('nome', 'Anna'));
      expect(r.corpo, containsPair('cognome', 'Bruni'));
      expect(r.corpo, containsPair('ruolo', 'LIVELLO_3'));
      expect(r.corpo, isNot(contains('nome_utente')));
      expect(r.corpo, isNot(contains('versione')));
      expect(r.intestazione('X-Operazione'), isNotEmpty);
      expect(server.richiesteA('GET /utenti'), hasLength(2));
      expect(
        find.text('Utenza creata: nome utente anna.bruni'),
        findsOneWidget,
      );
      expect(find.text('Utenza creata'), findsOneWidget);
      expect(_principale('Genera il codice di primo accesso'), findsOneWidget);
      expect(find.text('Bruni Anna'), findsOneWidget);
    });

    testWidgets('un LIVELLO_1 non può dare il ruolo di amministratore', (
      tester,
    ) async {
      await _entra(tester);
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await _tocca(tester, _menuRuolo());

      expect(find.text('Livello 1'), findsWidgets);
      expect(find.text('Livello 3'), findsWidgets);
      expect(
        find.text('Amministratore di sistema'),
        findsOneWidget,
      ); // la riga dell'elenco
    });

    testWidgets('un AMMINISTRATORE_SISTEMA lo può dare', (tester) async {
      await _entra(
        tester,
        ruolo: 'AMMINISTRATORE_SISTEMA',
        elenco: [_giulia()],
      );
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await _tocca(tester, _menuRuolo());

      expect(find.text('Amministratore di sistema'), findsWidgets);
    });

    testWidgets('nome vuoto o solo segni: errore e niente invio', (
      tester,
    ) async {
      final (_, server) = await _entra(tester);
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await scrivi(tester, _campo('Nome'), '--');
      await _scegliRuolo(tester, 'Livello 2');
      await _tocca(tester, _principale('Crea utenza'));

      expect(
        find.text('Il nome deve contenere almeno una lettera o una cifra.'),
        findsOneWidget,
      );
      expect(find.text('Scrivi il cognome.'), findsOneWidget);
      expect(server.richiesteA('POST /utenti'), isEmpty);
    });

    testWidgets(
      'un errore del Server resta nella finestra, con i dati scritti',
      (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti': [
              Risponde.errore(
                422,
                'NOME_TROPPO_LUNGO',
                messaggio: 'Nome troppo lungo per il Server.',
              ),
              Risponde.json(
                rispostaScritturaProva(id: _idNuova, versione: 1),
                stato: 201,
              ),
            ],
          },
        );
        await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
        await scrivi(tester, _campo('Nome'), 'Anna');
        await scrivi(tester, _campo('Cognome'), 'Bruni');
        await _scegliRuolo(tester, 'Livello 2');
        await _tocca(tester, _principale('Crea utenza'));

        expect(find.text('Nome troppo lungo per il Server.'), findsOneWidget);
        expect(find.text('Anna'), findsOneWidget);
        expect(find.text('Bruni'), findsOneWidget);

        // Dopo un errore chiaro i campi si possono correggere e si usa
        // un'operazione nuova.
        await scrivi(tester, _campo('Nome'), 'Anny');
        await _scegliRuolo(tester, 'Livello 2');
        await _tocca(tester, _principale('Crea utenza'));

        final richieste = server.richiesteA('POST /utenti');
        expect(richieste, hasLength(2));
        expect(
          richieste[0].intestazione('X-Operazione'),
          isNot(richieste[1].intestazione('X-Operazione')),
        );
      },
    );
  });

  group('modifica (DFE-56, DFE-57)', () {
    testWidgets(
      '«Salva» è disattivato finché non cambia qualcosa; si inviano solo i campi cambiati',
      (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            'PATCH /utenti/$_idGiulia': [
              Risponde.json(rispostaScritturaProva(versione: 4)),
            ],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _principale('Modifica'));

        expect(find.text('Nome utente: giulia.bianchi'), findsOneWidget);
        expect(_abilitato(tester, _principale('Salva')), isFalse);

        await scrivi(tester, _campo('Cognome'), ' Bianchini ');
        expect(_abilitato(tester, _principale('Salva')), isTrue);
        await _tocca(tester, _principale('Salva'));

        final r = server.richiesteA('PATCH /utenti/$_idGiulia').single;
        expect(r.corpo, containsPair('cognome', 'Bianchini'));
        expect(r.corpo, containsPair('versione', 3));
        expect(r.corpo, isNot(contains('nome')));
        expect(r.corpo, isNot(contains('ruolo')));
        expect(find.text('Utenza modificata.'), findsOneWidget);
        expect(server.richiesteA('GET /utenti'), hasLength(2));
      },
    );

    testWidgets('sulla propria utenza il ruolo non si cambia', (tester) async {
      await _entra(tester);
      await _apriRiga(tester, 'Rossi Mario (tu)');
      await _tocca(tester, _principale('Modifica'));

      expect(find.text('Il tuo ruolo non si cambia.'), findsOneWidget);
      final menu = tester.widget<DropdownButtonFormField<Object?>>(
        _menuRuolo(),
      );
      expect(menu.onChanged, isNull);
    });

    testWidgets('VERSIONE_NON_VALIDA: chiude la finestra, rilegge e avvisa', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        letture: [
          [_giulia(versione: 9)],
        ],
        altri: {
          'PATCH /utenti/$_idGiulia': [
            Risponde.errore(409, 'VERSIONE_NON_VALIDA'),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _principale('Modifica'));
      await scrivi(tester, _campo('Cognome'), 'Bianchini');
      await _tocca(tester, _principale('Salva'));

      expect(find.text('Modifica utenza'), findsNothing);
      expect(
        find.text(
          'L\'utenza era stata modificata da un altro operatore: controlla i dati.',
        ),
        findsOneWidget,
      );
      expect(server.richiesteA('GET /utenti'), hasLength(2));
    });

    testWidgets(
      'una versione diversa da quella inviata più uno rilegge e avvisa',
      (tester) async {
        await _entra(
          tester,
          altri: {
            'PATCH /utenti/$_idGiulia': [
              Risponde.json(rispostaScritturaProva(versione: 7)),
            ],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _principale('Modifica'));
        await scrivi(tester, _campo('Nome'), 'Giulietta');
        await _tocca(tester, _principale('Salva'));

        expect(find.text('Utenza modificata.'), findsOneWidget);
        // La scrittura è riuscita: è un'informazione, non un errore (DFE-75).
        final avviso = find.text(
          'L\'utenza era cambiata dall\'ultima lettura dell\'elenco: '
          'controlla i dati.',
        );
        expect(avviso, findsOneWidget);
        expect(
          tester
              .widget<RiquadroMessaggio>(
                find.ancestor(
                  of: avviso,
                  matching: find.byType(RiquadroMessaggio),
                ),
              )
              .errore,
          isFalse,
        );
        expect(
          find.textContaining('modificata da un altro operatore'),
          findsNothing,
        );
      },
    );

    testWidgets('un avviso del Server si mostra come informazione', (
      tester,
    ) async {
      await _entra(
        tester,
        altri: {
          'PATCH /utenti/$_idGiulia': [
            Risponde.json(
              rispostaScritturaProva(
                versione: 4,
                avviso: {
                  'codice': 'X',
                  'messaggio': 'Avviso di prova dal Server.',
                },
              ),
            ),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _principale('Modifica'));
      await scrivi(tester, _campo('Nome'), 'Giulietta');
      await _tocca(tester, _principale('Salva'));

      expect(find.text('Avviso di prova dal Server.'), findsOneWidget);
    });

    testWidgets('NON_TROVATO: chiude, rilegge e dice il messaggio del Server', (
      tester,
    ) async {
      await _entra(
        tester,
        letture: [
          [_io()],
        ],
        altri: {
          'PATCH /utenti/$_idGiulia': [
            Risponde.errore(
              404,
              'NON_TROVATO',
              messaggio: 'Utenza non trovata.',
            ),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _principale('Modifica'));
      await scrivi(tester, _campo('Nome'), 'Giulietta');
      await _tocca(tester, _principale('Salva'));

      expect(find.text('Utenza non trovata.'), findsOneWidget);
      expect(find.text('Bianchi Giulia'), findsNothing);
    });
  });

  group('conferme, «Riprova» e LAVORO_IN_SOSPESO (DFE-57, DFE-58)', () {
    testWidgets('disattivazione: conferma con le conseguenze, poi rilegge', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          'POST /utenti/$_idGiulia/disattivazione': [
            Risponde.json(rispostaScritturaProva(versione: 4)),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _pulsante('Disattiva'));

      expect(
        find.text('Disattivare l\'utenza di Giulia Bianchi?'),
        findsOneWidget,
      );
      expect(find.textContaining('esce subito dal gestionale'), findsOneWidget);
      expect(
        server.richiesteA('POST /utenti/$_idGiulia/disattivazione'),
        isEmpty,
      );

      await _tocca(tester, _principale('Conferma'));

      final r = server
          .richiesteA('POST /utenti/$_idGiulia/disattivazione')
          .single;
      expect(r.corpo, containsPair('versione', 3));
      expect(r.corpo, containsPair('conferma_lavoro_in_sospeso', false));
      expect(find.text('Utenza disattivata.'), findsOneWidget);
      expect(server.richiesteA('GET /utenti'), hasLength(2));
    });

    testWidgets('«Annulla» non scrive niente', (tester) async {
      final (_, server) = await _entra(tester);
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _pulsante('Reimposta password'));
      await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

      expect(find.textContaining('Reimpostare la password'), findsNothing);
      expect(
        server.richieste.where(
          (r) => r.metodo == 'POST' && r.uri.path.contains('utenti'),
        ),
        isEmpty,
      );
    });

    testWidgets(
      'rete caduta: dopo i tre tentativi «Riprova» riusa la stessa operazione',
      (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/disattivazione': [
              Fallisce.connessione(),
              Fallisce.connessione(),
              Fallisce.connessione(),
              Risponde.json(rispostaScritturaProva(versione: 4)),
            ],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Disattiva'));
        await _tocca(tester, _principale('Conferma'));
        await avanza(tester, const Duration(seconds: 5));

        expect(
          find.textContaining('Non riesco a raggiungere il Server'),
          findsOneWidget,
        );
        expect(find.textContaining('senza duplicarla'), findsOneWidget);
        expect(_principale('Riprova'), findsOneWidget);
        expect(
          server.richiesteA('POST /utenti/$_idGiulia/disattivazione'),
          hasLength(3),
        );

        await _tocca(tester, _principale('Riprova'));

        final inviate = server.richiesteA(
          'POST /utenti/$_idGiulia/disattivazione',
        );
        expect(inviate, hasLength(4));
        expect(
          inviate.map((r) => r.intestazione('X-Operazione')).toSet(),
          hasLength(1),
        );
        expect(find.text('Utenza disattivata.'), findsOneWidget);
      },
    );

    testWidgets(
      'LAVORO_IN_SOSPESO: «Procedi comunque» con la stessa operazione e la conferma',
      (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/reimpostazione-password': [
              Risponde.errore(
                409,
                'LAVORO_IN_SOSPESO',
                messaggio: 'Un PC ha ancora lavoro da inviare.',
                dettagli: [
                  {
                    'dispositivo': 'PC-SEDE-1',
                    'operazioni': 4,
                    'silenzioso': false,
                  },
                ],
              ),
              Risponde.json(rispostaScritturaProva(versione: 4)),
            ],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Reimposta password'));
        await _tocca(tester, _principale('Conferma'));

        expect(
          find.textContaining('Un PC ha ancora lavoro da inviare.'),
          findsOneWidget,
        );
        expect(
          find.textContaining('PC: PC-SEDE-1, operazioni da inviare: 4'),
          findsOneWidget,
        );
        expect(_principale('Procedi comunque'), findsOneWidget);
        expect(_principale('Conferma'), findsNothing);

        await _tocca(tester, _principale('Procedi comunque'));

        final inviate = server.richiesteA(
          'POST /utenti/$_idGiulia/reimpostazione-password',
        );
        expect(inviate, hasLength(2));
        expect(
          inviate[0].corpo,
          containsPair('conferma_lavoro_in_sospeso', false),
        );
        expect(
          inviate[1].corpo,
          containsPair('conferma_lavoro_in_sospeso', true),
        );
        expect(
          inviate[0].intestazione('X-Operazione'),
          inviate[1].intestazione('X-Operazione'),
        );
        // Reimpostata: si offre il codice.
        expect(find.text('Password reimpostata'), findsOneWidget);
      },
    );

    testWidgets('LAVORO_IN_SOSPESO: «Annulla» abbandona l\'operazione', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          'POST /utenti/$_idGiulia/disattivazione': [
            Risponde.errore(
              409,
              'LAVORO_IN_SOSPESO',
              messaggio: 'Lavoro in sospeso.',
            ),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _pulsante('Disattiva'));
      await _tocca(tester, _principale('Conferma'));
      await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

      expect(find.textContaining('Disattivare'), findsNothing);
      expect(
        server.richiesteA('POST /utenti/$_idGiulia/disattivazione'),
        hasLength(1),
      );
      expect(server.richiesteA('GET /utenti'), hasLength(1));
    });

    testWidgets(
      '«Procedi comunque» e poi rete caduta: il «Riprova» ripete la conferma con la stessa operazione',
      (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/disattivazione': [
              Risponde.errore(
                409,
                'LAVORO_IN_SOSPESO',
                messaggio: 'Lavoro in sospeso.',
              ),
              Fallisce.connessione(),
              Fallisce.connessione(),
              Fallisce.connessione(),
              Risponde.json(rispostaScritturaProva(versione: 4)),
            ],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Disattiva'));
        await _tocca(tester, _principale('Conferma'));
        await _tocca(tester, _principale('Procedi comunque'));
        await avanza(tester, const Duration(seconds: 5));
        expect(_principale('Riprova'), findsOneWidget);

        await _tocca(tester, _principale('Riprova'));

        final inviate = server.richiesteA(
          'POST /utenti/$_idGiulia/disattivazione',
        );
        expect(inviate, hasLength(5));
        expect(
          inviate.map((r) => r.intestazione('X-Operazione')).toSet(),
          hasLength(1),
        );
        expect(
          inviate.first.corpo,
          containsPair('conferma_lavoro_in_sospeso', false),
        );
        for (final r in inviate.skip(1)) {
          expect(r.corpo, containsPair('conferma_lavoro_in_sospeso', true));
        }
        expect(find.text('Utenza disattivata.'), findsOneWidget);
      },
    );

    testWidgets(
      'esito incerto e «Annulla»: l\'elenco si rilegge e l\'operatore è avvisato',
      (tester) async {
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti': [
              Fallisce.connessione(),
              Fallisce.connessione(),
              Fallisce.connessione(),
            ],
          },
        );
        await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
        await scrivi(tester, _campo('Nome'), 'Anna');
        await scrivi(tester, _campo('Cognome'), 'Bruni');
        await _scegliRuolo(tester, 'Livello 2');
        await _tocca(tester, _principale('Crea utenza'));
        await avanza(tester, const Duration(seconds: 5));
        // I campi non si cambiano più: sarebbe un'altra operazione.
        expect(tester.widget<TextFormField>(_campo('Nome')).enabled, isFalse);

        await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

        expect(
          find.text('Nuova utenza').evaluate().length,
          1,
        ); // solo il pulsante
        expect(
          find.text(
            'Non so se l\'operazione è stata registrata: controlla l\'elenco.',
          ),
          findsOneWidget,
        );
        expect(server.richiesteA('GET /utenti'), hasLength(2));
      },
    );

    testWidgets(
      'Esc e clic fuori non chiudono la finestra durante l\'invio né dopo un esito incerto',
      (tester) async {
        final attesa = Completer<Esito>();
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/disattivazione': [Attende(attesa.future)],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Disattiva'));
        await _tocca(tester, _principale('Conferma'));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await lascia(tester);
        await tester.tapAt(const Offset(4, 4));
        await lascia(tester);
        expect(
          find.text('Disattivare l\'utenza di Giulia Bianchi?'),
          findsOneWidget,
        );

        attesa.complete(Risponde.json(rispostaScritturaProva(versione: 4)));
        await lascia(tester);

        expect(
          find.text('Disattivare l\'utenza di Giulia Bianchi?'),
          findsNothing,
        );
        expect(find.text('Utenza disattivata.'), findsOneWidget);
        expect(server.richiesteA('GET /utenti'), hasLength(2));
      },
    );

    testWidgets(
      'un modulo con dati scritti non si chiude con un clic fuori dopo un errore incerto',
      (tester) async {
        await _entra(
          tester,
          altri: {
            'POST /utenti': [
              Fallisce.connessione(),
              Fallisce.connessione(),
              Fallisce.connessione(),
            ],
          },
        );
        await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
        await scrivi(tester, _campo('Nome'), 'Anna');
        await scrivi(tester, _campo('Cognome'), 'Bruni');
        await _scegliRuolo(tester, 'Livello 2');
        await _tocca(tester, _principale('Crea utenza'));
        await avanza(tester, const Duration(seconds: 5));

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await lascia(tester);

        // Esc passa da «Annulla»: si chiude, ma rileggendo l'elenco.
        expect(find.text('Nuova utenza').evaluate().length, 1);
        expect(
          find.text(
            'Non so se l\'operazione è stata registrata: controlla l\'elenco.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('riattivazione: conferma e poi offerta del codice', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          'POST /utenti/$_idPaolo/riattivazione': [
            Risponde.json(rispostaScritturaProva(id: _idPaolo, versione: 4)),
          ],
        },
      );
      await _apriRiga(tester, 'Verdi Paolo');
      await _tocca(tester, _pulsante('Riattiva'));
      expect(find.textContaining('torna al primo accesso'), findsOneWidget);
      await _tocca(tester, _principale('Conferma'));

      final r = server
          .richiesteA('POST /utenti/$_idPaolo/riattivazione')
          .single;
      expect(r.corpo, isNot(contains('conferma_lavoro_in_sospeso')));
      expect(find.text('Utenza riattivata'), findsOneWidget);
    });

    testWidgets(
      'OPERAZIONE_SU_SE_STESSI del Server: si mostra il suo messaggio',
      (tester) async {
        await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/disattivazione': [
              Risponde.errore(
                403,
                'OPERAZIONE_SU_SE_STESSI',
                messaggio: 'Non puoi farlo sulla tua utenza.',
              ),
            ],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Disattiva'));
        await _tocca(tester, _principale('Conferma'));

        expect(find.text('Non puoi farlo sulla tua utenza.'), findsOneWidget);
        expect(_principale('Conferma'), findsOneWidget);
      },
    );
  });

  group('codice di primo accesso (DFE-59)', () {
    const codice = 'Qx7mK2pL';

    Future<(ProviderContainer, ServerPerPercorso)> conCodice(
      WidgetTester tester, {
      List<Esito>? risposte,
    }) async {
      final r = await _entra(
        tester,
        altri: {
          'POST /utenti/$_idAnna/codice-primo-accesso':
              risposte ??
              [
                Risponde.json({'codice_primo_accesso': codice}),
              ],
        },
      );
      await _apriRiga(tester, 'Neri Anna');
      await _tocca(tester, _pulsante('Genera codice'));
      return r;
    }

    testWidgets(
      'compare una volta, senza X-Operazione, e non si chiude con Esc né fuori',
      (tester) async {
        final (_, server) = await conCodice(tester);

        expect(find.text(codice), findsOneWidget);
        expect(
          find.text(
            'Il codice non si può rileggere: consegnalo ora all\'utente.',
          ),
          findsOneWidget,
        );
        final r = server
            .richiesteA('POST /utenti/$_idAnna/codice-primo-accesso')
            .single;
        expect(r.intestazione('X-Operazione'), isNull);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await lascia(tester);
        expect(find.text(codice), findsOneWidget);
        await tester.tapAt(const Offset(4, 4));
        await lascia(tester);
        expect(find.text(codice), findsOneWidget);

        await _tocca(tester, find.text('Ho consegnato il codice'));

        expect(find.text(codice), findsNothing);
        expect(find.byType(FinestraCodice), findsNothing);
        // Il codice non resta in nessun testo della schermata.
        expect(testiVisibili(tester).where((t) => t.contains(codice)), isEmpty);
      },
    );

    /// Registra le risposte finte dei due canali degli appunti: quello di
    /// Flutter, che il codice non deve usare, e quello riservato (DFE-74).
    List<String?> fintiAppunti(
      WidgetTester tester, {
      required Future<Object?> Function(MethodCall) riservato,
    }) {
      final normali = <String?>[];
      final messaggero = tester.binding.defaultBinaryMessenger;
      messaggero.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') {
          normali.add((c.arguments as Map)['text'] as String?);
        }
        return null;
      });
      messaggero.setMockMethodCallHandler(canaleAppunti, riservato);
      addTearDown(() {
        messaggero.setMockMethodCallHandler(SystemChannels.platform, null);
        messaggero.setMockMethodCallHandler(canaleAppunti, null);
      });
      return normali;
    }

    testWidgets('«Copia» copia il codice senza spazi, fuori dalla cronologia '
        '(DFE-74)', (tester) async {
      String? copiato;
      final normali = fintiAppunti(
        tester,
        riservato: (chiamata) async {
          if (chiamata.method == 'copia') {
            copiato = chiamata.arguments as String;
          }
          return null;
        },
      );
      await conCodice(tester);

      await _tocca(tester, _pulsante('Copia'));

      expect(copiato, codice);
      expect(normali, isEmpty);
      expect(find.text('Copiato'), findsOneWidget);
    });

    testWidgets('se la copia non riesce lo dice e non ripiega sugli appunti '
        'normali (DFE-74)', (tester) async {
      final normali = fintiAppunti(
        tester,
        riservato: (_) async => throw PlatformException(code: 'appunti'),
      );
      await conCodice(tester);

      await _tocca(tester, _pulsante('Copia'));

      expect(find.textContaining('Copia non riuscita'), findsOneWidget);
      expect(find.text('Copiato'), findsNothing);
      expect(normali, isEmpty);
    });

    testWidgets(
      'rete caduta: nessun ritento da solo, il messaggio e un nuovo codice a richiesta',
      (tester) async {
        final (_, server) = await conCodice(
          tester,
          risposte: [
            Fallisce.connessione(),
            Risponde.json({'codice_primo_accesso': codice}),
          ],
        );
        await avanza(tester, const Duration(seconds: 10));

        expect(
          find.textContaining(
            'Non so se il codice è stato generato: generane uno nuovo.',
          ),
          findsOneWidget,
        );
        expect(
          server.richiesteA('POST /utenti/$_idAnna/codice-primo-accesso'),
          hasLength(1),
        );

        await _tocca(tester, _principale('Genera un nuovo codice'));

        expect(
          server.richiesteA('POST /utenti/$_idAnna/codice-primo-accesso'),
          hasLength(2),
        );
        expect(find.text(codice), findsOneWidget);
      },
    );

    testWidgets('un errore del Server si può chiudere o ripetere', (
      tester,
    ) async {
      await conCodice(
        tester,
        risposte: [
          Risponde.errore(
            409,
            'PASSWORD_GIA_IMPOSTATA',
            messaggio: 'Non serve il codice.',
          ),
        ],
      );

      expect(find.text('Non serve il codice.'), findsOneWidget);
      expect(find.textContaining('Non so se'), findsNothing);
      expect(_principale('Riprova'), findsOneWidget);

      await _tocca(tester, find.widgetWithText(TextButton, 'Chiudi'));
      expect(find.byType(FinestraCodice), findsNothing);
    });

    testWidgets('se la sessione finisce la finestra sparisce con il codice', (
      tester,
    ) async {
      final (c, _) = await conCodice(tester);
      expect(find.text(codice), findsOneWidget);

      c.read(sessioneProvider.notifier).chiudi();
      await lascia(tester);

      expect(find.text(codice), findsNothing);
      expect(find.byType(FinestraCodice), findsNothing);
      expect(find.text('Accesso'), findsOneWidget);
    });

    testWidgets(
      'se la rilettura chiude la sessione, l\'offerta non compare sopra il login',
      (tester) async {
        await _entra(
          tester,
          letture: [
            Risponde.errore(
              401,
              'NON_AUTENTICATO',
              messaggio: 'Sessione scaduta.',
            ),
          ],
          altri: {
            'POST /utenti': [
              Risponde.json(
                rispostaScritturaProva(id: _idNuova, versione: 1),
                stato: 201,
              ),
            ],
          },
        );
        await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
        await scrivi(tester, _campo('Nome'), 'Anna');
        await scrivi(tester, _campo('Cognome'), 'Bruni');
        await _scegliRuolo(tester, 'Livello 2');
        await _tocca(tester, _principale('Crea utenza'));
        await lascia(tester);

        expect(find.text('Utenza creata'), findsNothing);
        expect(find.byType(FinestraOffertaCodice), findsNothing);
        expect(find.text('Accesso'), findsOneWidget);
      },
    );

    testWidgets('dopo la creazione si genera il codice dall\'offerta', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          'POST /utenti': [
            Risponde.json(
              rispostaScritturaProva(
                id: _idNuova,
                versione: 1,
                altro: {'nome_utente': 'anna.bruni'},
              ),
              stato: 201,
            ),
          ],
          'POST /utenti/$_idNuova/codice-primo-accesso': [
            Risponde.json({'codice_primo_accesso': codice}),
          ],
        },
      );
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await scrivi(tester, _campo('Nome'), 'Anna');
      await scrivi(tester, _campo('Cognome'), 'Bruni');
      await _scegliRuolo(tester, 'Livello 2');
      await _tocca(tester, _principale('Crea utenza'));
      await _tocca(tester, _principale('Genera il codice di primo accesso'));

      expect(find.text(codice), findsOneWidget);
      expect(find.text('Nome utente: anna.bruni'), findsOneWidget);
      expect(
        server.richiesteA('POST /utenti/$_idNuova/codice-primo-accesso'),
        hasLength(1),
      );
    });
  });

  group('a 150 % (RNF-13) niente overflow in 1280×720', () {
    testWidgets('elenco e finestre', (tester) async {
      final (_, _) = await _entra(
        tester,
        ruolo: 'AMMINISTRATORE_SISTEMA',
        scala: 150,
        elenco: [
          utenzaJson(
            id: _idGiulia,
            nome: 'Maria Alessandra',
            cognome: 'Della Rovere Montefeltro-Castelbarco',
            nomeUtente: 'maria.alessandra.della.rovere',
            bloccatoFinoA: DateTime.now()
                .add(const Duration(hours: 3))
                .toUtc()
                .toIso8601String(),
          ),
          _io(ruolo: 'AMMINISTRATORE_SISTEMA'),
          _anna,
          _paolo,
        ],
        altri: {
          'POST /utenti/$_idGiulia/disattivazione': [
            Risponde.errore(
              409,
              'LAVORO_IN_SOSPESO',
              messaggio:
                  'Un PC di sede ha ancora operazioni di questo utente da '
                  'inviare al Server: se procedi potrebbero andare perse.',
              dettagli: [
                {
                  'dispositivo': 'PC-SEDE-PRINCIPALE',
                  'operazioni': 12,
                  'silenzioso': true,
                },
              ],
            ),
          ],
          'POST /utenti/$_idAnna/codice-primo-accesso': [
            Risponde.json({'codice_primo_accesso': 'Qx7mK2pLbN4t'}),
          ],
        },
      );
      expect(tester.takeException(), isNull);

      await _apriRiga(
        tester,
        'Della Rovere Montefeltro-Castelbarco Maria Alessandra',
      );
      expect(tester.takeException(), isNull);
      await _tocca(tester, _pulsante('Disattiva'));
      await _tocca(tester, _principale('Conferma'));
      expect(find.text('Procedi comunque'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await _tocca(tester, _menuRuolo());
      await _tocca(tester, find.text('Amministratore di sistema').last);
      expect(tester.takeException(), isNull);
      await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

      await _apriRiga(tester, 'Rossi Mario (tu)');
      await _tocca(tester, _principale('Modifica'));
      expect(tester.takeException(), isNull);
      await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

      await _apriRiga(tester, 'Neri Anna');
      await _tocca(tester, _pulsante('Genera codice'));
      expect(find.text('Qx7mK2pLbN4t'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final bottone = tester.getRect(find.text('Ho consegnato il codice'));
      expect(bottone.bottom, lessThanOrEqualTo(720));
      expect(bottone.right, lessThanOrEqualTo(1280));
    });
  });

  group('ruoli senza la voce Utenze (P8)', () {
    for (final ruolo in ['LIVELLO_2', 'LIVELLO_3']) {
      testWidgets('$ruolo non vede la pagina e non legge l\'elenco', (
        tester,
      ) async {
        final (_, server) = await _entra(tester, ruolo: ruolo);

        expect(find.text('Cognome e nome'), findsNothing);
        expect(server.richiesteA('GET /utenti'), isEmpty);
      });
    }
  });

  group('correzioni dopo le prove a mano', () {
    const senzaNome = 'Scrivi il nome.';
    const senzaCognome = 'Scrivi il cognome.';
    const senzaRuolo = 'Scegli il ruolo.';

    testWidgets('nuova utenza: nessun errore prima di «Crea utenza», poi '
        'spariscono correggendo (DFE-73)', (tester) async {
      await _entra(tester);
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await scrivi(tester, _campo('Nome'), 'A');

      expect(find.text(senzaCognome), findsNothing);
      expect(find.text(senzaRuolo), findsNothing);

      await scrivi(tester, _campo('Nome'), '');
      expect(find.text(senzaNome), findsNothing);

      await _tocca(tester, _principale('Crea utenza'));
      expect(find.text(senzaNome), findsOneWidget);
      expect(find.text(senzaCognome), findsOneWidget);
      expect(find.text(senzaRuolo), findsOneWidget);

      await scrivi(tester, _campo('Nome'), 'Anna');
      expect(find.text(senzaNome), findsNothing);
      expect(find.text(senzaCognome), findsOneWidget);
    });

    testWidgets(
      'modifica utenza: l\'errore compare solo con «Salva» (DFE-73)',
      (tester) async {
        final (_, server) = await _entra(tester);
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _principale('Modifica'));
        await scrivi(tester, _campo('Cognome'), '');
        expect(find.text(senzaCognome), findsNothing);

        await _tocca(tester, _principale('Salva'));
        expect(find.text(senzaCognome), findsOneWidget);
        expect(server.richiesteA('PATCH /utenti/$_idGiulia'), isEmpty);
      },
    );

    testWidgets('disattivando un\'utenza cambiata dall\'ultima lettura, '
        'l\'avviso è un\'informazione (DFE-75)', (tester) async {
      await _entra(
        tester,
        altri: {
          'POST /utenti/$_idGiulia/disattivazione': [
            Risponde.json(rispostaScritturaProva(versione: 7)),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _pulsante('Disattiva'));
      await _tocca(tester, _principale('Conferma'));

      expect(find.text('Utenza disattivata.'), findsOneWidget);
      final avviso = find.text(
        'L\'utenza era cambiata dall\'ultima lettura dell\'elenco: '
        'controlla i dati.',
      );
      expect(avviso, findsOneWidget);
      final riquadro = find.ancestor(
        of: avviso,
        matching: find.byType(RiquadroMessaggio),
      );
      expect(tester.widget<RiquadroMessaggio>(riquadro).errore, isFalse);
    });

    testWidgets('le utenze disattivate sono nel grigio di colori.dart '
        '(DFE-76)', (tester) async {
      await _entra(tester);

      Color? colore(String testo) =>
          tester.widget<Text>(find.text(testo)).style?.color;
      expect(colore('Verdi Paolo'), coloreRigaSpenta);
      expect(colore('Neri Anna'), isNot(coloreRigaSpenta));
    });
  });

  group('decisioni confermate dopo la rilettura dell\'Advisor (18/12/2026)', () {
    /// Appunti finti: la prima voce è quello che c'è dentro. Con
    /// [primaDiSvuotare] lo svuotamento finisce solo quando finisce lei.
    ({String? Function() testo, void Function(String?) imposta}) appunti(
      WidgetTester tester, {
      Future<void> Function()? primaDiSvuotare,
    }) {
      String? contenuto;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (chiamata) async {
          if (chiamata.method == 'Clipboard.getData') {
            return contenuto == null ? null : {'text': contenuto};
          }
          return null;
        },
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        canaleAppunti,
        (chiamata) async {
          if (chiamata.method == 'copia') {
            contenuto = chiamata.arguments as String;
          }
          if (chiamata.method == 'svuota') {
            await primaDiSvuotare?.call();
            contenuto = null;
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger
          ..setMockMethodCallHandler(SystemChannels.platform, null)
          ..setMockMethodCallHandler(canaleAppunti, null);
      });
      return (testo: () => contenuto, imposta: (v) => contenuto = v);
    }

    testWidgets('il ruolo di una nuova utenza non ha un valore iniziale', (
      tester,
    ) async {
      final (_, server) = await _entra(tester);
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      expect(find.text('Scegli il ruolo'), findsOneWidget);
      await scrivi(tester, _campo('Nome'), 'Anna');
      await scrivi(tester, _campo('Cognome'), 'Bruni');

      await _tocca(tester, _principale('Crea utenza'));

      expect(find.text('Scegli il ruolo.'), findsOneWidget);
      expect(server.richiesteA('POST /utenti'), isEmpty);
    });

    for (final stato in [500, 502, 503]) {
      testWidgets(
        'un $stato su una scrittura è un esito incerto: «Riprova» con la stessa operazione',
        (tester) async {
          final (_, server) = await _entra(
            tester,
            altri: {
              'POST /utenti/$_idGiulia/disattivazione': [
                Risponde.errore(
                  stato,
                  'ERRORE_INTERNO',
                  messaggio: 'Errore interno.',
                ),
                Risponde.json(rispostaScritturaProva(versione: 4)),
              ],
            },
          );
          await _apriRiga(tester, 'Bianchi Giulia');
          await _tocca(tester, _pulsante('Disattiva'));
          await _tocca(tester, _principale('Conferma'));

          expect(
            find.textContaining('Non so se l\'operazione è stata registrata'),
            findsOneWidget,
          );
          expect(_principale('Riprova'), findsOneWidget);

          await _tocca(tester, _principale('Riprova'));

          final inviate = server.richiesteA(
            'POST /utenti/$_idGiulia/disattivazione',
          );
          expect(inviate, hasLength(2));
          expect(
            inviate[0].intestazione('X-Operazione'),
            inviate[1].intestazione('X-Operazione'),
          );
          expect(find.text('Utenza disattivata.'), findsOneWidget);
        },
      );
    }

    testWidgets('un 5xx sulla creazione blocca i campi: niente doppioni', (
      tester,
    ) async {
      await _entra(
        tester,
        altri: {
          'POST /utenti': [
            Risponde.errore(
              500,
              'ERRORE_INTERNO',
              messaggio: 'Errore interno.',
            ),
          ],
        },
      );
      await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
      await scrivi(tester, _campo('Nome'), 'Anna');
      await scrivi(tester, _campo('Cognome'), 'Bruni');
      await _scegliRuolo(tester, 'Livello 2');
      await _tocca(tester, _principale('Crea utenza'));

      expect(tester.widget<TextFormField>(_campo('Nome')).enabled, isFalse);
      expect(_principale('Riprova'), findsOneWidget);
    });

    testWidgets('un 5xx sul codice dice «Non so se…» e non si ripete da solo', (
      tester,
    ) async {
      final (_, server) = await _entra(
        tester,
        altri: {
          'POST /utenti/$_idAnna/codice-primo-accesso': [
            Risponde.errore(
              500,
              'ERRORE_INTERNO',
              messaggio: 'Errore interno.',
            ),
          ],
        },
      );
      await _apriRiga(tester, 'Neri Anna');
      await _tocca(tester, _pulsante('Genera codice'));

      expect(
        find.textContaining(
          'Non so se il codice è stato generato: generane uno nuovo.',
        ),
        findsOneWidget,
      );
      expect(_principale('Genera un nuovo codice'), findsOneWidget);
      expect(
        server.richiesteA('POST /utenti/$_idAnna/codice-primo-accesso'),
        hasLength(1),
      );
    });

    testWidgets('LAVORO_IN_SOSPESO con un PC silenzioso lo dice', (
      tester,
    ) async {
      await _entra(
        tester,
        altri: {
          'POST /utenti/$_idGiulia/disattivazione': [
            Risponde.errore(
              409,
              'LAVORO_IN_SOSPESO',
              messaggio: 'Un PC non risponde da qualche minuto.',
              // Lo stesso utente può avere lavoro su più PC.
              dettagli: [
                {
                  'dispositivo': 'PC-SEDE',
                  'operazioni': null,
                  'silenzioso': true,
                },
                {
                  'dispositivo': 'PC-SALA',
                  'operazioni': 2,
                  'silenzioso': false,
                },
              ],
            ),
          ],
        },
      );
      await _apriRiga(tester, 'Bianchi Giulia');
      await _tocca(tester, _pulsante('Disattiva'));
      await _tocca(tester, _principale('Conferma'));

      expect(find.textContaining('PC: PC-SEDE'), findsOneWidget);
      expect(
        find.textContaining(
          'Il PC non si collega da più di 5 minuti: potrebbe avere lavoro non inviato.',
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('PC: PC-SALA, operazioni da inviare: 2'),
        findsOneWidget,
      );
    });

    testWidgets('dopo la consegna gli appunti con il codice si svuotano', (
      tester,
    ) async {
      final a = appunti(tester);
      final c = await _entra(
        tester,
        altri: {
          'POST /utenti/$_idAnna/codice-primo-accesso': [
            Risponde.json({'codice_primo_accesso': 'Qx7mK2pL'}),
          ],
        },
      );
      expect(c.$1, isNotNull);
      await _apriRiga(tester, 'Neri Anna');
      await _tocca(tester, _pulsante('Genera codice'));
      await _tocca(tester, _pulsante('Copia'));
      expect(a.testo(), 'Qx7mK2pL');

      await _tocca(tester, find.text('Ho consegnato il codice'));
      await lascia(tester);

      // Svuotati del tutto, senza un testo vuoto nella cronologia (DFE-74).
      expect(a.testo(), isNull);
    });

    testWidgets('se negli appunti c\'è altro, non si toccano', (tester) async {
      final a = appunti(tester);
      await _entra(
        tester,
        altri: {
          'POST /utenti/$_idAnna/codice-primo-accesso': [
            Risponde.json({'codice_primo_accesso': 'Qx7mK2pL'}),
          ],
        },
      );
      await _apriRiga(tester, 'Neri Anna');
      await _tocca(tester, _pulsante('Genera codice'));
      await _tocca(tester, _pulsante('Copia'));
      a.imposta('altro testo copiato dopo');

      await _tocca(tester, find.text('Ho consegnato il codice'));
      await lascia(tester);

      expect(a.testo(), 'altro testo copiato dopo');
    });

    testWidgets('senza «Copia» gli appunti non si toccano', (tester) async {
      final a = appunti(tester);
      a.imposta('prima');
      await _entra(
        tester,
        altri: {
          'POST /utenti/$_idAnna/codice-primo-accesso': [
            Risponde.json({'codice_primo_accesso': 'Qx7mK2pL'}),
          ],
        },
      );
      await _apriRiga(tester, 'Neri Anna');
      await _tocca(tester, _pulsante('Genera codice'));
      await _tocca(tester, find.text('Ho consegnato il codice'));
      await lascia(tester);

      expect(a.testo(), 'prima');
    });

    group('la «X» con una finestra di Utenze aperta (DFE-94)', () {
      const semplice = 'Chiudere Fratres Manager?';

      /// Preme la «X», controlla il titolo della domanda e risponde «Resta».
      Future<void> chiede(WidgetTester tester, String titolo) async {
        AppExitResponse? risposta;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposta = r,
          ),
        );
        await lascia(tester);
        expect(find.text(titolo), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Resta'));
        await lascia(tester);
        expect(risposta, AppExitResponse.cancel);
      }

      Future<void> apriNuova(WidgetTester tester) =>
          _tocca(tester, _principale('Nuova utenza'));

      testWidgets('«Nuova utenza» vuota: domanda semplice', (tester) async {
        await _entra(tester);
        await apriNuova(tester);

        await chiede(tester, semplice);
      });

      for (final (campo, riempi) in [
        ('Nome', true),
        ('Cognome', true),
        ('ruolo', false),
      ]) {
        testWidgets('«Nuova utenza» con solo il $campo: dice che si perde, e '
            '«Resta» lo tiene', (tester) async {
          await _entra(tester);
          await apriNuova(tester);
          if (riempi) {
            await scrivi(tester, _campo(campo), 'Anna');
          } else {
            await _scegliRuolo(tester, 'Livello 3');
          }

          await chiede(tester, 'Abbandonare la nuova utenza?');

          // Il menu a tendina tiene anche una copia delle voci, non a schermo.
          expect(find.text(riempi ? 'Anna' : 'Livello 3'), findsWidgets);
        });
      }

      testWidgets('«Chiudi comunque» chiude', (tester) async {
        await _entra(
          tester,
          altri: {
            'POST /accesso/uscita': [const Risponde(204, '')],
          },
        );
        await apriNuova(tester);
        await scrivi(tester, _campo('Nome'), 'Anna');

        final risposta = WidgetsBinding.instance.handleRequestAppExit();
        await confermaDomanda(tester, 'Chiudi comunque');
        await lascia(tester);

        expect(await risposta, AppExitResponse.exit);
      });

      testWidgets('chiusa con «Annulla», torna la domanda semplice', (
        tester,
      ) async {
        await _entra(tester);
        await apriNuova(tester);
        await scrivi(tester, _campo('Nome'), 'Anna');
        await _tocca(tester, find.widgetWithText(TextButton, 'Annulla'));

        await chiede(tester, semplice);
      });

      testWidgets('«Modifica utenza»: semplice finché non cambia niente, poi '
          'dice che si perde', (tester) async {
        await _entra(tester);
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _principale('Modifica'));
        await chiede(tester, semplice);

        await scrivi(tester, _campo('Cognome'), 'Bianchini');

        await chiede(tester, 'Abbandonare le modifiche?');
        expect(find.text('Bianchini'), findsOneWidget);
      });

      for (final (caso, titolo, creazione) in [
        ('creazione', 'Non so se l\'utenza è stata creata', true),
        ('modifica', 'Non so se la modifica è stata registrata', false),
      ]) {
        testWidgets('$caso dall\'esito incerto: lo dice', (tester) async {
          final cadute = List<Esito>.filled(3, Fallisce.connessione());
          await _entra(
            tester,
            altri: {'POST /utenti': cadute, 'PATCH /utenti/$_idGiulia': cadute},
          );
          if (creazione) {
            await apriNuova(tester);
            await scrivi(tester, _campo('Nome'), 'Anna');
            await scrivi(tester, _campo('Cognome'), 'Bruni');
            await _scegliRuolo(tester, 'Livello 3');
            await _tocca(tester, _principale('Crea utenza'));
          } else {
            await _apriRiga(tester, 'Bianchi Giulia');
            await _tocca(tester, _principale('Modifica'));
            await scrivi(tester, _campo('Cognome'), 'Bianchini');
            await _tocca(tester, _principale('Salva'));
          }
          await avanza(tester, const Duration(seconds: 5));
          expect(_principale('Riprova'), findsOneWidget);

          await chiede(tester, titolo);
        });
      }

      const genera = 'POST /utenti/$_idAnna/codice-primo-accesso';
      const nonConsegnato = 'Chiudere senza aver consegnato il codice?';

      testWidgets('codice a schermo: lo dice, anche dopo «Copia»; consegnato, '
          'domanda semplice', (tester) async {
        appunti(tester);
        await _entra(
          tester,
          altri: {
            genera: [
              Risponde.json({'codice_primo_accesso': 'Qx7mK2pL'}),
            ],
          },
        );
        await _apriRiga(tester, 'Neri Anna');
        await _tocca(tester, _pulsante('Genera codice'));

        await chiede(tester, nonConsegnato);
        await _tocca(tester, _pulsante('Copia'));
        await chiede(tester, nonConsegnato);
        expect(find.text('Ho consegnato il codice'), findsOneWidget);

        await _tocca(tester, find.text('Ho consegnato il codice'));
        await chiede(tester, semplice);
      });

      testWidgets('codice non generato: domanda semplice', (tester) async {
        await _entra(
          tester,
          altri: {
            genera: [Risponde.errore(400, 'ERRORE_DI_PROVA')],
          },
        );
        await _apriRiga(tester, 'Neri Anna');
        await _tocca(tester, _pulsante('Genera codice'));

        await chiede(tester, semplice);
      });

      testWidgets('a 150 % la domanda sul codice sta nella finestra', (
        tester,
      ) async {
        await _entra(
          tester,
          altri: {
            genera: [
              Risponde.json({'codice_primo_accesso': 'Qx7mK2pL'}),
            ],
            'PUT /accesso/scala-testo': [const Risponde(204, '')],
          },
        );
        await _apriRiga(tester, 'Neri Anna');
        await _tocca(tester, _pulsante('Genera codice'));
        // La scala si cambia a finestra aperta: a 150 % l'elenco non mostra
        // tutte le righe insieme.
        await a150(tester);
        await lascia(tester);

        await chiede(tester, nonConsegnato);

        expect(tester.takeException(), isNull);
      });

      testWidgets('senza collegamento chiude subito, anche con dati scritti '
          '(DFE-95)', (tester) async {
        final (_, server) = await _entra(tester);
        await apriNuova(tester);
        await scrivi(tester, _campo('Nome'), 'Anna');
        for (var i = 0; i < 6; i++) {
          server.programma('GET /stato', Fallisce.connessione());
        }
        await avanza(tester, const Duration(seconds: 12));
        expect(find.text('Server non raggiungibile'), findsOneWidget);

        AppExitResponse? risposta;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposta = r,
          ),
        );
        await lascia(tester);

        expect(find.text('Abbandonare la nuova utenza?'), findsNothing);
        expect(risposta, AppExitResponse.exit);
      });
    });

    group('la «X» con il codice copiato svuota gli appunti (DFE-96)', () {
      const codice = 'Qx7mK2pL';
      Future<void> lento() =>
          Future<void>.delayed(const Duration(milliseconds: 600));

      Future<(ProviderContainer, ServerPerPercorso)> copiato(
        WidgetTester tester, {
        Map<String, List<Esito>> altri = const {},
      }) async {
        final entrato = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idAnna/codice-primo-accesso': [
              Risponde.json({'codice_primo_accesso': codice}),
            ],
            'POST /accesso/uscita': [const Risponde(204, '')],
            ...altri,
          },
        );
        await _apriRiga(tester, 'Neri Anna');
        await _tocca(tester, _pulsante('Genera codice'));
        await _tocca(tester, _pulsante('Copia'));
        return entrato;
      }

      /// La «X»: tiene la risposta e che cosa c'era negli appunti quando è
      /// arrivata, cioè quando l'app si sarebbe chiusa.
      List<(AppExitResponse, String?)> chiudi(String? Function() appunti) {
        final risposte = <(AppExitResponse, String?)>[];
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposte.add((r, appunti())),
          ),
        );
        return risposte;
      }

      testWidgets('con il collegamento: chiude a appunti vuoti', (
        tester,
      ) async {
        final a = appunti(tester, primaDiSvuotare: lento);
        await copiato(tester);
        expect(a.testo(), codice);

        final risposte = chiudi(a.testo);
        await confermaDomanda(tester, 'Chiudi comunque');
        await lascia(tester);

        expect(risposte, [(AppExitResponse.exit, null)]);
        // Anche la finestra, sparendo con l'uscita, chiede di svuotare.
        await lascia(tester);
      });

      testWidgets('senza collegamento: chiude subito, a appunti vuoti', (
        tester,
      ) async {
        final a = appunti(tester, primaDiSvuotare: lento);
        final (_, server) = await copiato(tester);
        for (var i = 0; i < 6; i++) {
          server.programma('GET /stato', Fallisce.connessione());
        }
        await avanza(tester, const Duration(seconds: 12));
        expect(find.text('Server non raggiungibile'), findsOneWidget);

        final risposte = chiudi(a.testo);
        await lascia(tester);

        expect(risposte, [(AppExitResponse.exit, null)]);
      });

      testWidgets('una seconda «X» durante lo svuotamento lo aspetta', (
        tester,
      ) async {
        final a = appunti(tester, primaDiSvuotare: lento);
        await copiato(tester);

        final prima = chiudi(a.testo);
        await confermaDomanda(tester, 'Chiudi comunque');
        await tester.pump(const Duration(milliseconds: 100));
        final seconda = chiudi(a.testo);
        await lascia(tester);

        expect(prima, [(AppExitResponse.exit, null)]);
        expect(seconda, [(AppExitResponse.exit, null)]);
      });

      testWidgets('«Resta» non li tocca', (tester) async {
        final a = appunti(tester);
        await copiato(tester);

        final risposte = chiudi(a.testo);
        await confermaDomanda(tester, 'Resta');
        await lascia(tester);

        expect(risposte, [(AppExitResponse.cancel, codice)]);
      });

      testWidgets('se negli appunti c\'è altro, resta', (tester) async {
        final a = appunti(tester);
        await copiato(tester);
        a.imposta('altro testo copiato dopo');

        final risposte = chiudi(a.testo);
        await confermaDomanda(tester, 'Chiudi comunque');
        await lascia(tester);

        expect(risposte, [(AppExitResponse.exit, 'altro testo copiato dopo')]);
      });

      testWidgets('se gli appunti non rispondono si chiude lo stesso, dopo '
          'un secondo', (tester) async {
        final mai = Completer<void>();
        final a = appunti(tester, primaDiSvuotare: () => mai.future);
        await copiato(tester);

        final risposte = chiudi(a.testo);
        await confermaDomanda(tester, 'Chiudi comunque');
        await tester.pump(const Duration(milliseconds: 500));
        expect(risposte, isEmpty, reason: 'aspetta gli appunti');

        await lascia(tester);
        expect(risposte, [(AppExitResponse.exit, codice)]);
      });
    });

    group('chiusura e uscita con una scrittura in corso (DFE-42)', () {
      Future<(Completer<Esito>, ServerPerPercorso)> inVolo(
        WidgetTester tester,
      ) async {
        final attesa = Completer<Esito>();
        final (_, server) = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/disattivazione': [Attende(attesa.future)],
            'POST /accesso/uscita': [const Risponde(204, '')],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Disattiva'));
        await _tocca(tester, _principale('Conferma'));
        return (attesa, server);
      }

      testWidgets('la «X»: «Resta» annulla la chiusura', (tester) async {
        final (attesa, server) = await inVolo(tester);

        final risposta = WidgetsBinding.instance.handleRequestAppExit();
        await lascia(tester);
        expect(find.text('C\'è un\'operazione in corso'), findsOneWidget);
        expect(find.textContaining('Chiudere comunque?'), findsOneWidget);
        await tester.tap(find.widgetWithText(TextButton, 'Resta'));
        await lascia(tester);

        expect(await risposta, AppExitResponse.cancel);
        expect(server.richiesteA('POST /accesso/uscita'), isEmpty);
        attesa.complete(Risponde.json(rispostaScritturaProva(versione: 4)));
        await lascia(tester);
      });

      testWidgets('la «X»: «Chiudi comunque» fa l\'uscita e chiude', (
        tester,
      ) async {
        final (attesa, server) = await inVolo(tester);

        final risposta = WidgetsBinding.instance.handleRequestAppExit();
        await lascia(tester);
        await tester.tap(find.widgetWithText(FilledButton, 'Chiudi comunque'));
        await lascia(tester);

        expect(await risposta, AppExitResponse.exit);
        expect(server.richiesteA('POST /accesso/uscita'), hasLength(1));
        attesa.complete(Risponde.json(rispostaScritturaProva(versione: 4)));
        await lascia(tester);
      });

      /// Il salvataggio finisce mentre la domanda è aperta: si chiudono la sua
      /// finestra (DFE-70) e la domanda, che vale come «Resta» (DFE-71).
      Future<void> finisceSottoLaDomanda(
        WidgetTester tester,
        Completer<Esito> attesa,
        Esito esito, {
        required Finder finestra,
      }) async {
        AppExitResponse? risposta;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposta = r,
          ),
        );
        await lascia(tester);
        expect(find.text('C\'è un\'operazione in corso'), findsOneWidget);

        attesa.complete(esito);
        await lascia(tester);

        expect(tester.takeException(), isNull);
        expect(finestra, findsNothing);
        expect(find.text('C\'è un\'operazione in corso'), findsNothing);
        expect(risposta, AppExitResponse.cancel);
      }

      testWidgets('salvata con la domanda aperta: si chiudono la conferma e la '
          'domanda (DFE-70, DFE-71)', (tester) async {
        final (attesa, _) = await inVolo(tester);

        await finisceSottoLaDomanda(
          tester,
          attesa,
          Risponde.json(rispostaScritturaProva(versione: 4)),
          finestra: find.widgetWithText(FilledButton, 'Conferma'),
        );

        expect(find.text('Utenza disattivata.'), findsOneWidget);
      });

      for (final (caso, esito, messaggio) in [
        (
          'riuscita',
          Risponde.json(rispostaScritturaProva(versione: 4)),
          'Utenza modificata.',
        ),
        (
          'in conflitto',
          Risponde.errore(409, 'VERSIONE_NON_VALIDA'),
          'L\'utenza era stata modificata da un altro operatore: controlla i '
              'dati.',
        ),
      ]) {
        testWidgets('modifica $caso con la domanda aperta: si chiudono il '
            'modulo e la domanda (DFE-70, DFE-71)', (tester) async {
          final attesa = Completer<Esito>();
          await _entra(
            tester,
            altri: {
              'PATCH /utenti/$_idGiulia': [Attende(attesa.future)],
            },
          );
          await _apriRiga(tester, 'Bianchi Giulia');
          await _tocca(tester, _principale('Modifica'));
          await scrivi(tester, _campo('Cognome'), 'Bianchini');
          await _tocca(tester, _principale('Salva'));

          await finisceSottoLaDomanda(
            tester,
            attesa,
            esito,
            finestra: find.text('Modifica utenza'),
          );

          expect(find.text(messaggio), findsOneWidget);
        });
      }
      testWidgets('creata con la domanda aperta: resta solo l\'offerta del '
          'codice (DFE-70, DFE-71)', (tester) async {
        final attesa = Completer<Esito>();
        await _entra(
          tester,
          altri: {
            'POST /utenti': [Attende(attesa.future)],
          },
        );
        await _tocca(tester, find.widgetWithText(FilledButton, 'Nuova utenza'));
        await scrivi(tester, _campo('Nome'), 'Anna');
        await scrivi(tester, _campo('Cognome'), 'Bruni');
        await _tocca(tester, _menuRuolo());
        await _tocca(tester, find.text('Livello 3').last);
        await _tocca(tester, _principale('Crea utenza'));
        AppExitResponse? risposta;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposta = r,
          ),
        );
        await lascia(tester);

        attesa.complete(
          Risponde.json(
            rispostaScritturaProva(id: _idNuova, versione: 1),
            stato: 201,
          ),
        );
        await lascia(tester);
        expect(tester.takeException(), isNull);
        expect(_principale('Crea utenza'), findsNothing);
        expect(find.text('C\'è un\'operazione in corso'), findsNothing);
        expect(
          _principale('Genera il codice di primo accesso'),
          findsOneWidget,
        );
        expect(risposta, AppExitResponse.cancel);
      });

      testWidgets('salvataggio non riuscito: la domanda si chiude e l\'errore '
          'si legge (DFE-71)', (tester) async {
        final (attesa, _) = await inVolo(tester);
        AppExitResponse? risposta;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposta = r,
          ),
        );
        await lascia(tester);

        attesa.complete(Risponde.errore(400, 'ERRORE_DI_PROVA'));
        await lascia(tester);

        expect(find.text('C\'è un\'operazione in corso'), findsNothing);
        expect(find.text('Messaggio di prova.'), findsOneWidget);
        expect(_principale('Conferma'), findsOneWidget);
        expect(risposta, AppExitResponse.cancel);
      });

      testWidgets('con un\'altra scrittura in volo la domanda resta, e si '
          'chiude quando finisce anche quella (DFE-71)', (tester) async {
        final attesa = Completer<Esito>();
        final (container, _) = await _entra(
          tester,
          altri: {
            'POST /utenti/$_idGiulia/disattivazione': [Attende(attesa.future)],
          },
        );
        await _apriRiga(tester, 'Bianchi Giulia');
        await _tocca(tester, _pulsante('Disattiva'));
        await _tocca(tester, _principale('Conferma'));
        final altra = Completer<void>();
        unawaited(
          container.read(scrittureInCorsoProvider).segui(() => altra.future),
        );
        AppExitResponse? risposta;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => risposta = r,
          ),
        );
        await lascia(tester);

        attesa.complete(Risponde.json(rispostaScritturaProva(versione: 4)));
        await lascia(tester);

        // La finestra di salvataggio si chiude da sotto la domanda.
        expect(tester.takeException(), isNull);
        expect(_principale('Conferma'), findsNothing);
        expect(find.text('C\'è un\'operazione in corso'), findsOneWidget);
        expect(risposta, isNull);

        altra.complete();
        await lascia(tester);

        expect(find.text('C\'è un\'operazione in corso'), findsNothing);
        expect(risposta, AppExitResponse.cancel);
      });

      testWidgets('«Esci»: la scrittura finisce con la domanda aperta, la '
          'sessione resta (DFE-71)', (tester) async {
        final (container, _) = await _entra(tester);
        final attesa = Completer<void>();
        unawaited(
          container.read(scrittureInCorsoProvider).segui(() => attesa.future),
        );
        await tester.tap(paginaProtetta());
        await lascia(tester);
        expect(find.textContaining('Uscire comunque?'), findsOneWidget);

        attesa.complete();
        await lascia(tester);

        expect(find.textContaining('Uscire comunque?'), findsNothing);
        expect(container.read(sessioneProvider), isNotNull);
      });
      testWidgets('la «X» senza scritture in corso fa la domanda semplice', (
        tester,
      ) async {
        await _entra(
          tester,
          altri: {
            'POST /accesso/uscita': [const Risponde(204, '')],
          },
        );

        final risposta = WidgetsBinding.instance.handleRequestAppExit();
        await lascia(tester);

        await passiBrevi(tester);
        expect(find.text('C\'è un\'operazione in corso'), findsNothing);
        expect(find.text('Chiudere Fratres Manager?'), findsOneWidget);
        await confermaDomanda(tester, 'Chiudi');
        await lascia(tester);
        expect(await risposta, AppExitResponse.exit);
      });

      /// Il Server smette di rispondere: dopo due controlli falliti c'è la
      /// copertura «Non collegato».
      Future<void> cadeIlServer(
        WidgetTester tester,
        ServerPerPercorso server,
      ) async {
        for (var i = 0; i < 6; i++) {
          server.programma('GET /stato', Fallisce.connessione());
        }
        await avanza(tester, const Duration(seconds: 12));
        expect(find.text('Server non raggiungibile'), findsOneWidget);
      }

      testWidgets('la «X» senza collegamento chiude subito, senza chiedere '
          '(DFE-69)', (tester) async {
        final (attesa, server) = await inVolo(tester);
        await cadeIlServer(tester, server);

        AppExitResponse? esito;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then((r) => esito = r),
        );
        await lascia(tester);

        expect(find.text('C\'è un\'operazione in corso'), findsNothing);
        expect(esito, AppExitResponse.exit);
        expect(server.richiesteA('POST /accesso/uscita'), isEmpty);
        attesa.complete(Risponde.json(rispostaScritturaProva(versione: 4)));
        await lascia(tester);
      });

      testWidgets('con la domanda già aperta, caduto il collegamento, una '
          'seconda «X» chiude (DFE-69)', (tester) async {
        final (attesa, server) = await inVolo(tester);
        AppExitResponse? prima;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then((r) => prima = r),
        );
        await lascia(tester);
        expect(find.text('C\'è un\'operazione in corso'), findsOneWidget);
        await cadeIlServer(tester, server);
        // La domanda è sotto la copertura: la prima richiesta non ha risposta.
        expect(prima, isNull);

        AppExitResponse? seconda;
        unawaited(
          WidgetsBinding.instance.handleRequestAppExit().then(
            (r) => seconda = r,
          ),
        );
        await lascia(tester);

        expect(seconda, AppExitResponse.exit);
        expect(server.richiesteA('POST /accesso/uscita'), isEmpty);
        attesa.complete(Risponde.json(rispostaScritturaProva(versione: 4)));
        await lascia(tester);
      });

      testWidgets(
        '«Esci» con una scrittura in volo: «Resta» lascia la sessione, '
        '«Esci comunque» la chiude',
        (tester) async {
          // Le finestre di scrittura coprono «Esci» mentre la scrittura è in
          // volo: la si tiene in volo direttamente sul contatore.
          final (container, _) = await _entra(
            tester,
            altri: {
              'POST /accesso/uscita': [const Risponde(204, '')],
            },
          );
          final attesa = Completer<void>();
          unawaited(
            container.read(scrittureInCorsoProvider).segui(() => attesa.future),
          );

          await tester.tap(paginaProtetta());
          await lascia(tester);
          expect(find.textContaining('Uscire comunque?'), findsOneWidget);
          await tester.tap(find.widgetWithText(TextButton, 'Resta'));
          await lascia(tester);
          expect(container.read(sessioneProvider), isNotNull);

          await tester.tap(paginaProtetta());
          await lascia(tester);
          await tester.tap(find.widgetWithText(FilledButton, 'Esci comunque'));
          await lascia(tester);

          expect(container.read(sessioneProvider), isNull);
          attesa.complete();
        },
      );
    });
  });
}

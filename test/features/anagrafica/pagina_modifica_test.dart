/// Le modifiche dalla scheda (DFE-81, DFE-82): finestre per sezione e azioni.
library;

import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/interfaccia/riquadro_messaggio.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:fratres_manager/features/anagrafica/interfaccia/esito_scheda.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import '../accesso/prova_app.dart';
import 'dati_prova.dart';

final _id = idDonatore(12);
final _lettura = 'GET /donatori/$_id';
final _modifica = 'PATCH /donatori/$_id';

const _abbandono = 'Abbandonare le modifiche?';

/// La scheda di base con [campi] al posto di quelli predefiniti.
Risponde _scheda([Map<String, Object?> campi = const {}]) =>
    Risponde.json({...schedaJson(), ...campi});

/// Una scrittura riuscita; la scheda di base ha la versione 3.
Risponde _scritta({int versione = 4, Map<String, Object?>? avviso}) =>
    Risponde.json({'id': _id, 'versione': versione, 'avviso': ?avviso});

/// La scheda letta all'apertura e, dopo una scrittura, riletta.
List<Esito> _due([Map<String, Object?> campi = const {}]) => [
  _scheda(campi),
  _scheda(campi),
];

Future<(ProviderContainer, ServerPerPercorso)> _apri(
  WidgetTester tester, {
  List<Esito>? letture,
  List<Esito> modifiche = const [],
  String ruolo = 'LIVELLO_1',
  int scala = 100,
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    'POST /accesso': [
      Risponde.json(rispostaAccesso(ruolo: ruolo, scalaTesto: scala)),
    ],
    'POST /accesso/uscita': [Risponde.json(<String, Object?>{})],
    _lettura: letture ?? _due(),
    _modifica: modifiche.isEmpty ? [_scritta()] : modifiche,
    ...altri,
  });
  final c = await apriApp(tester, server);
  await accediDalModulo(tester);
  c.read(routerProvider).go(percorsoScheda(_id));
  await lascia(tester);
  return (c, server);
}

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.ensureVisible(cosa);
  await tester.pump();
  await tester.tap(cosa);
  await lascia(tester);
}

Finder _modificaSezione(String sezione) =>
    find.byKey(ValueKey('modifica-$sezione'));
Finder _azione(String testo) => find.widgetWithText(OutlinedButton, testo);
Finder get _salva => find.widgetWithText(FilledButton, 'Salva');
Finder get _conferma => find.widgetWithText(FilledButton, 'Conferma');
Finder get _riprova => find.widgetWithText(FilledButton, 'Riprova');
Finder get _annulla => find.widgetWithText(TextButton, 'Annulla');

Finder _campo(String etichetta) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(TextFormField, etichetta),
);

Future<void> _scrivi(
  WidgetTester tester,
  String etichetta,
  String testo,
) async {
  await tester.ensureVisible(_campo(etichetta));
  await tester.pump();
  await tester.enterText(_campo(etichetta), testo);
  await lascia(tester);
}

/// Sceglie [voce] dall'elenco a discesa [etichetta].
Future<void> _scegli(WidgetTester tester, String etichetta, String voce) async {
  await _tocca(tester, find.byKey(ValueKey(etichetta)));
  await tester.tap(find.text(voce).last);
  await lascia(tester);
}

bool _attivo(WidgetTester tester, Finder pulsante) =>
    tester.widget<ButtonStyleButton>(pulsante).onPressed != null;

/// Il corpo dell'unica modifica inviata, senza l'ora.
Map<String, Object?> _corpo(ServerPerPercorso server) =>
    {...server.richiesteA(_modifica).single.corpo! as Map<String, Object?>}
      ..remove('ora_modifica');

void main() {
  testWidgets('«Salva» è spento finché non cambia niente', (tester) async {
    final (_, server) = await _apri(tester);
    await _tocca(tester, _modificaSezione('anagrafica'));

    expect(_attivo(tester, _salva), isFalse);
    await _scrivi(tester, 'Nome', 'Annamaria');
    expect(_attivo(tester, _salva), isTrue);
    // Tornando com'era non c'è più niente da salvare.
    await _scrivi(tester, 'Nome', ' Anna ');
    expect(_attivo(tester, _salva), isFalse);
    expect(server.richiesteA(_modifica), isEmpty);
  });

  testWidgets('parte solo il campo cambiato, con la versione letta, e la '
      'scheda si rilegge', (tester) async {
    final (_, server) = await _apri(
      tester,
      ruolo: 'LIVELLO_2',
      letture: [
        _scheda(),
        _scheda({'nome': 'Annamaria', 'versione': 4}),
      ],
    );
    await _tocca(tester, _modificaSezione('anagrafica'));
    await _scrivi(tester, 'Nome', 'Annamaria');

    await _tocca(tester, _salva);

    expect(_corpo(server), {'nome': 'Annamaria', 'versione': 3});
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Scheda modificata.'), findsOneWidget);
    expect(find.text('Prova Annamaria'), findsOneWidget);
    expect(find.text(messaggioSchedaCambiata), findsNothing);
    expect(server.richiesteA(_lettura), hasLength(2));
  });

  testWidgets('un campo svuotato parte come null', (tester) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({'telefono': '000 111', 'email': 'anna@example.com'}),
    );
    await _tocca(tester, _modificaSezione('recapiti'));
    await _scrivi(tester, 'Telefono', '');

    await _tocca(tester, _salva);

    expect(_corpo(server), {'telefono': null, 'versione': 3});
  });

  testWidgets('un valore vecchio non valido non ferma il resto', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({
        'email': 'senza chiocciola',
        'codice_fiscale': 'VECCHIO',
        'cognome': '...',
      }),
    );
    await _tocca(tester, _modificaSezione('recapiti'));
    await _scrivi(tester, 'CAP', '00000');
    await _tocca(tester, _salva);

    expect(_corpo(server), {'cap': '00000', 'versione': 3});
  });

  testWidgets('in Anagrafica, cognome e codice fiscale vecchi non fermano il '
      'resto', (tester) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({'cognome': '...', 'codice_fiscale': 'VECCHIO'}),
    );
    await _tocca(tester, _modificaSezione('anagrafica'));
    await _scegli(tester, 'Sesso', 'Maschio');

    await _tocca(tester, _salva);

    expect(_corpo(server), {'sesso': 'M', 'versione': 3});
  });

  testWidgets('un gruppo che il client non conosce si apre e non si invia', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({'gruppo_sanguigno': 'Z'}),
    );
    await _tocca(tester, _modificaSezione('sanitari'));
    expect(_attivo(tester, _salva), isFalse);
    await _scrivi(tester, 'Note', 'Prova');

    await _tocca(tester, _salva);

    expect(_corpo(server), {'note': 'Prova', 'versione': 3});
  });

  testWidgets('un motivo che il client non conosce si apre e non si invia', (
    tester,
  ) async {
    await _apri(
      tester,
      letture: _due({
        'stato': 'NON_ATTIVO',
        'stato_mostrato': 'NON_ATTIVO',
        'motivo_non_attivo': 'MOTIVO_NUOVO',
      }),
    );

    await _tocca(tester, _azione('Cambia stato'));

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(_attivo(tester, _conferma), isFalse);
  });

  testWidgets('il codice fiscale presente non si toglie', (tester) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({'codice_fiscale': 'ZZZAAA80A01Z001Z'}),
    );
    await _tocca(tester, _modificaSezione('anagrafica'));
    await _scrivi(tester, 'Codice fiscale', '');
    await _tocca(tester, _salva);

    expect(
      find.text('Il codice fiscale si può correggere ma non togliere.'),
      findsOneWidget,
    );
    expect(server.richiesteA(_modifica), isEmpty);
  });

  testWidgets('dati sanitari e preferenze: «età fertile» non parte mai', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({
        'sesso': 'F',
        'eta_fertile': true,
        'gruppo_sanguigno': 'A',
      }),
    );
    await _tocca(tester, _modificaSezione('sanitari'));
    await _scegli(tester, 'Gruppo sanguigno', 'Non indicato');
    await _tocca(tester, find.widgetWithText(OutlinedButton, 'Solo weekend'));

    await _tocca(tester, _salva);

    expect(_corpo(server), {
      'gruppo_sanguigno': null,
      'giorni_preferiti': 96,
      'versione': 3,
    });
  });

  testWidgets('il testo di Access resta se non si sceglie un comune', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({'luogo_nascita_testo': 'Paese di Access'}),
    );
    await _tocca(tester, _modificaSezione('anagrafica'));
    expect(
      find.text('Luogo di nascita nell\'archivio di Access: Paese di Access'),
      findsOneWidget,
    );
    await _scrivi(tester, 'Nome', 'Annamaria');

    await _tocca(tester, _salva);

    expect(_corpo(server), {'nome': 'Annamaria', 'versione': 3});
  });

  testWidgets('un comune scelto dall\'elenco: parte il codice e la riga di '
      'Access sparisce', (tester) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({'luogo_nascita_testo': 'Paese di Access'}),
      altri: {
        'GET /comuni': [
          Risponde.json([
            {'codice_catastale': 'X002', 'nome': 'Comune di Prova'},
          ]),
        ],
      },
    );
    await _tocca(tester, _modificaSezione('anagrafica'));
    await _scrivi(tester, 'Comune di nascita', 'Com');
    await avanza(tester, const Duration(seconds: 1));

    await tester.tap(find.text('Comune di Prova (X002)'));
    await lascia(tester);

    expect(find.textContaining('archivio di Access'), findsNothing);
    await _tocca(tester, _salva);
    expect(_corpo(server), {'luogo_nascita_codice': 'X002', 'versione': 3});
  });

  testWidgets('il comune di nascita salvato si toglie svuotando il campo', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      letture: _due({
        'luogo_nascita_codice': 'X001',
        'luogo_nascita': 'Comune di Prova',
      }),
    );
    await _tocca(tester, _modificaSezione('anagrafica'));
    expect(_attivo(tester, _salva), isFalse);
    await _scrivi(tester, 'Comune di nascita', '');

    await _tocca(tester, _salva);

    expect(_corpo(server), {'luogo_nascita_codice': null, 'versione': 3});
  });

  testWidgets('chi non è più donna perde l\'età fertile: lo si dice prima', (
    tester,
  ) async {
    await _apri(tester, letture: _due({'sesso': 'F', 'eta_fertile': true}));
    await _tocca(tester, _modificaSezione('anagrafica'));
    const avviso = '«Età fertile» e la data della sua verifica si svuotano.';
    expect(find.text(avviso), findsNothing);

    await _scegli(tester, 'Sesso', 'Maschio');

    expect(find.widgetWithText(RiquadroMessaggio, avviso), findsOneWidget);
  });

  group('comune già scritto: Invio non lo cambia', () {
    final omonimi = Risponde.json([
      {'codice_catastale': 'X001', 'nome': 'Comune di Prova'},
      {'codice_catastale': 'X002', 'nome': 'Comune di Prova'},
    ]);

    Future<void> clicEInvio(WidgetTester tester, String etichetta) async {
      await _tocca(tester, _campo(etichetta));
      await avanza(tester, const Duration(seconds: 1));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await lascia(tester);
    }

    testWidgets('di nascita, con due omonimi', (tester) async {
      await _apri(
        tester,
        letture: _due({
          'luogo_nascita_codice': 'X002',
          'luogo_nascita': 'Comune di Prova',
        }),
        altri: {
          'GET /comuni': [omonimi, omonimi],
        },
      );
      await _tocca(tester, _modificaSezione('anagrafica'));

      await clicEInvio(tester, 'Comune di nascita');

      expect(find.text('Codice catastale: X002'), findsOneWidget);
      expect(_attivo(tester, _salva), isFalse);
    });

    testWidgets('di residenza, testo libero', (tester) async {
      await _apri(
        tester,
        letture: _due({'comune_residenza': 'Comune di'}),
        altri: {
          'GET /comuni': [omonimi, omonimi],
        },
      );
      await _tocca(tester, _modificaSezione('recapiti'));

      await clicEInvio(tester, 'Comune di residenza');

      expect(_attivo(tester, _salva), isFalse);
    });
  });

  testWidgets('il messaggio di prima non resta dopo «Annulla»', (tester) async {
    await _apri(tester, letture: _due());
    await _tocca(tester, _modificaSezione('anagrafica'));
    await _scrivi(tester, 'Nome', 'Annamaria');
    await _tocca(tester, _salva);
    expect(find.text('Scheda modificata.'), findsOneWidget);

    await _tocca(tester, _modificaSezione('recapiti'));
    await _tocca(tester, _annulla);

    expect(find.text('Scheda modificata.'), findsNothing);
  });

  group('cambia stato', () {
    testWidgets('il motivo è obbligatorio, e si avvisa della prenotazione', (
      tester,
    ) async {
      final (_, server) = await _apri(
        tester,
        letture: _due({'benemerito': true}),
        modifiche: [
          _scritta(
            avviso: {
              'codice': 'PRENOTAZIONE_ANNULLATA',
              'messaggio': 'La prenotazione del 02/01/2027 è stata annullata.',
            },
          ),
        ],
      );
      await _tocca(tester, _azione('Cambia stato'));
      expect(_attivo(tester, _conferma), isFalse);

      await _scegli(tester, 'Stato', 'Non attivo');
      expect(find.textContaining('viene annullata'), findsOneWidget);
      expect(find.textContaining('«benemerito»'), findsOneWidget);
      await _tocca(tester, _conferma);
      expect(find.text('Scegli il motivo.'), findsOneWidget);
      expect(server.richiesteA(_modifica), isEmpty);

      await _scegli(tester, 'Motivo', 'Non viene più');
      await _tocca(tester, _conferma);

      expect(_corpo(server), {
        'stato': 'NON_ATTIVO',
        'motivo_non_attivo': 'NON_VIENE_PIU',
        'versione': 3,
      });
      expect(find.text('Stato cambiato.'), findsOneWidget);
      expect(
        find.text('La prenotazione del 02/01/2027 è stata annullata.'),
        findsOneWidget,
      );
    });

    testWidgets('tornando attivo parte il solo stato, e una versione salita '
        'di più non allarma', (tester) async {
      final (_, server) = await _apri(
        tester,
        letture: _due({
          'stato': 'NON_ATTIVO',
          'stato_mostrato': 'NON_ATTIVO',
          'motivo_non_attivo': 'NON_VIENE_PIU',
        }),
        modifiche: [_scritta(versione: 6)],
      );
      await _tocca(tester, _azione('Cambia stato'));
      await _scegli(tester, 'Stato', 'Attivo');
      await _tocca(tester, _conferma);

      expect(_corpo(server), {'stato': 'ATTIVO', 'versione': 3});
      expect(find.text('Stato cambiato.'), findsOneWidget);
      expect(find.text(messaggioSchedaCambiata), findsNothing);
    });

    testWidgets('di un non attivo si corregge il solo motivo, senza avviso', (
      tester,
    ) async {
      final (_, server) = await _apri(
        tester,
        letture: _due({
          'stato': 'NON_ATTIVO',
          'stato_mostrato': 'NON_ATTIVO',
          'motivo_non_attivo': 'NON_VIENE_PIU',
        }),
      );
      await _tocca(tester, _azione('Cambia stato'));
      await _scegli(tester, 'Motivo', 'Oltre i 70 anni');
      expect(find.textContaining('viene annullata'), findsNothing);

      await _tocca(tester, _conferma);

      expect(_corpo(server), {
        'motivo_non_attivo': 'OLTRE_70_ANNI',
        'versione': 3,
      });
    });

    testWidgets('di un sospeso si parte dallo stato salvato, «Attivo»', (
      tester,
    ) async {
      await _apri(tester, letture: _due({'stato_mostrato': 'SOSPESO'}));

      await _tocca(tester, _azione('Cambia stato'));

      expect(
        find.descendant(
          of: find.byKey(const ValueKey('Stato')),
          matching: find.text('Attivo'),
        ),
        findsOneWidget,
      );
      expect(_attivo(tester, _conferma), isFalse);
    });
  });

  group('verifica età fertile', () {
    testWidgets('solo per le donne', (tester) async {
      await _apri(tester, letture: _due({'sesso': 'M'}));

      expect(_azione('Verifica età fertile'), findsNothing);
    });

    testWidgets('nessuna risposta pronta, e anche il «Sì» di prima si invia', (
      tester,
    ) async {
      final (_, server) = await _apri(
        tester,
        letture: _due({
          'sesso': 'F',
          'eta_fertile': true,
          'eta_fertile_verificata_il': '2025-06-01',
        }),
        // Stesso valore nello stesso giorno: la versione non sale.
        modifiche: [_scritta(versione: 3)],
      );
      await _tocca(tester, _azione('Verifica età fertile'));
      expect(
        find.text('Età fertile: Sì, ultima verifica il 01/06/2025.'),
        findsOneWidget,
      );
      expect(_attivo(tester, _conferma), isFalse);

      await _scegli(tester, 'È ancora in età fertile?', 'Sì');
      await _tocca(tester, _conferma);

      expect(_corpo(server), {'eta_fertile': true, 'versione': 3});
      expect(find.text('Verifica registrata.'), findsOneWidget);
      expect(find.text(messaggioSchedaCambiata), findsNothing);
    });
  });

  group('togli il segno', () {
    testWidgets('il pulsante c\'è solo con il segno', (tester) async {
      await _apri(tester);

      expect(find.textContaining('Togli il segno'), findsNothing);
    });

    testWidgets('«telefono da verificare», con conferma', (tester) async {
      final (_, server) = await _apri(
        tester,
        letture: _due({'telefono': '000 111', 'telefono_da_verificare': true}),
      );
      await _tocca(tester, _azione('Togli il segno «telefono da verificare»'));
      expect(find.textContaining('000 111. Togli il segno'), findsOneWidget);
      expect(server.richiesteA(_modifica), isEmpty);

      await _tocca(tester, _conferma);

      expect(_corpo(server), {'telefono_da_verificare': false, 'versione': 3});
      expect(find.text('Segno tolto.'), findsOneWidget);
    });

    testWidgets('«da rivedere» si svuota con null', (tester) async {
      final (_, server) = await _apri(
        tester,
        letture: _due({'da_rivedere': 'Controllo di prova'}),
      );
      await _tocca(tester, _azione('Togli il segno «da rivedere»'));

      await _tocca(tester, _conferma);

      expect(_corpo(server), {'da_rivedere': null, 'versione': 3});
    });
  });

  group('che cosa è cambiato nel frattempo', () {
    Future<void> cambiaNome(WidgetTester tester) async {
      await _tocca(tester, _modificaSezione('anagrafica'));
      await _scrivi(tester, 'Nome', 'Annamaria');
      await _tocca(tester, _salva);
    }

    testWidgets('la versione salita di più: si dice di controllare', (
      tester,
    ) async {
      await _apri(tester, modifiche: [_scritta(versione: 6)]);

      await cambiaNome(tester);

      expect(find.text(messaggioSchedaCambiata), findsOneWidget);
      expect(find.text('Scheda modificata.'), findsOneWidget);
    });

    testWidgets('versione non valida: si chiude, si rilegge e lo si dice', (
      tester,
    ) async {
      final (_, server) = await _apri(
        tester,
        modifiche: [Risponde.errore(422, 'VERSIONE_NON_VALIDA')],
      );

      await cambiaNome(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(messaggioSchedaModificata), findsOneWidget);
      expect(server.richiesteA(_lettura), hasLength(2));
    });

    testWidgets('anonimizzata: si legge soltanto, i pulsanti si spengono', (
      tester,
    ) async {
      await _apri(
        tester,
        letture: [
          _scheda(),
          _scheda({'anonimizzato_il': '2027-01-10T09:00:00+01:00'}),
        ],
        modifiche: [
          Risponde.errore(
            409,
            'SCHEDA_ANONIMIZZATA',
            messaggio: 'La scheda è anonimizzata.',
          ),
        ],
      );

      await cambiaNome(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('La scheda è anonimizzata.'), findsOneWidget);
      expect(_attivo(tester, _modificaSezione('anagrafica')), isFalse);
      expect(_attivo(tester, _modificaSezione('recapiti')), isFalse);
      expect(_attivo(tester, _modificaSezione('sanitari')), isFalse);
      expect(_attivo(tester, _azione('Cambia stato')), isFalse);
    });

    testWidgets('unita a un\'altra: un messaggio solo, con «Apri la scheda»', (
      tester,
    ) async {
      final unita = Risponde.errore(
        404,
        'SCHEDA_UNITA',
        messaggio: 'La scheda è stata unita.',
        dettagli: [
          {'id': idDonatore(9), 'matricola': 9},
        ],
      );
      await _apri(tester, letture: [_scheda(), unita], modifiche: [unita]);

      await cambiaNome(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('La scheda è stata unita.'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Apri la scheda'),
        findsOneWidget,
      );
    });

    testWidgets('rilettura fallita dopo il salvataggio: niente modifiche su '
        'dati vecchi', (tester) async {
      await _apri(
        tester,
        letture: [_scheda(), Risponde.errore(400, 'ERRORE_HTTP')],
      );

      await cambiaNome(tester);

      expect(find.text('Scheda modificata.'), findsOneWidget);
      expect(_attivo(tester, _modificaSezione('anagrafica')), isFalse);
      expect(_attivo(tester, _azione('Cambia stato')), isFalse);
    });

    testWidgets('codice fiscale di un\'altra scheda: la finestra resta, con '
        '«Apri la scheda»', (tester) async {
      final altra = idDonatore(9);
      final (c, _) = await _apri(
        tester,
        modifiche: [
          Risponde.errore(
            409,
            'CODICE_FISCALE_GIA_PRESENTE',
            messaggio: 'Codice già presente.',
            dettagli: [
              {'id': altra, 'matricola': 9},
            ],
          ),
        ],
        altri: {
          'GET /donatori/$altra': [Risponde.json(schedaJson(matricola: 9))],
        },
      );
      await _tocca(tester, _modificaSezione('anagrafica'));
      await _scrivi(tester, 'Codice fiscale', 'ZZZAAA80A01Z001Z');
      await _tocca(tester, _salva);
      expect(find.text('Codice già presente.'), findsOneWidget);

      await _tocca(
        tester,
        find.widgetWithText(OutlinedButton, 'Apri la scheda'),
      );
      expect(find.text(_abbandono), findsOneWidget);
      await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));
      expect(find.text('Codice già presente.'), findsOneWidget);
      await _tocca(
        tester,
        find.widgetWithText(OutlinedButton, 'Apri la scheda'),
      );
      await _tocca(
        tester,
        find.widgetWithText(FilledButton, 'Lascia la pagina'),
      );

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Matricola 9'), findsOneWidget);
      expect(
        c.read(routerProvider).routeInformationProvider.value.uri.path,
        percorsoScheda(altra),
      );
    });
  });

  group('esito incerto', () {
    List<Esito> treCadute([Esito? poi]) => [
      Fallisce.connessione(),
      Fallisce.connessione(),
      Fallisce.connessione(),
      ?poi,
    ];

    Future<void> salvaSenzaRisposta(WidgetTester tester) async {
      await _tocca(tester, _modificaSezione('anagrafica'));
      await _scrivi(tester, 'Nome', 'Annamaria');
      await _tocca(tester, _salva);
      await avanza(tester, const Duration(seconds: 5));
    }

    testWidgets('campi bloccati, e «Riprova» ripete la stessa operazione', (
      tester,
    ) async {
      final (_, server) = await _apri(tester, modifiche: treCadute(_scritta()));
      await salvaSenzaRisposta(tester);

      expect(find.textContaining('senza duplicarla'), findsOneWidget);
      expect(tester.widget<TextFormField>(_campo('Nome')).enabled, isFalse);
      await _tocca(tester, _riprova);

      final richieste = server.richiesteA(_modifica);
      expect(richieste, hasLength(4));
      expect({
        for (final r in richieste) r.intestazione('X-Operazione'),
      }, hasLength(1));
      expect({for (final r in richieste) '${r.corpo}'}, hasLength(1));
      expect(find.text('Scheda modificata.'), findsOneWidget);
    });

    testWidgets('annullando si rilegge e si dice di controllare', (
      tester,
    ) async {
      final (_, server) = await _apri(tester, modifiche: treCadute());
      await salvaSenzaRisposta(tester);

      await _tocca(tester, _annulla);

      expect(find.text(messaggioModificaIncerta), findsOneWidget);
      expect(server.richiesteA(_lettura), hasLength(2));
    });
  });

  group('chiusura con la «X»', () {
    testWidgets('con dati scritti chiede, e con «Resta» li tiene', (
      tester,
    ) async {
      final (c, _) = await _apri(tester);
      await _tocca(tester, _modificaSezione('anagrafica'));
      await _scrivi(tester, 'Nome', 'Annamaria');

      final risposta = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);
      expect(find.text(_abbandono), findsOneWidget);
      await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));

      expect(await risposta, AppExitResponse.cancel);
      expect(c.read(sessioneProvider), isNotNull);
      expect(_campo('Nome'), findsOneWidget);
    });

    testWidgets('a finestra chiusa la domanda non parla di modifiche', (
      tester,
    ) async {
      await _apri(tester);
      await _tocca(tester, _modificaSezione('anagrafica'));
      await _scrivi(tester, 'Nome', 'Annamaria');
      await _tocca(tester, _annulla);

      AppExitResponse? esito;
      unawaited(
        WidgetsBinding.instance.handleRequestAppExit().then((r) => esito = r),
      );
      await passiBrevi(tester);

      expect(find.text(_abbandono), findsNothing);
      expect(find.text('Chiudere Fratres Manager?'), findsOneWidget);
      await confermaDomanda(tester, 'Chiudi');
      await lascia(tester);
      expect(esito, AppExitResponse.exit);
    });
  });

  group('a 150 %', () {
    const piena = {
      'sesso': 'F',
      'data_nascita': '1960-04-09',
      'luogo_nascita_testo': 'Un paese dal nome molto lungo dell\'archivio',
      'telefono': '000 111',
      'telefono_da_verificare': true,
      'da_rivedere': 'Controllo di prova lungo abbastanza da andare a capo',
      'benemerito': true,
    };

    for (final (nome, apre) in [
      ('anagrafica', () => _modificaSezione('anagrafica')),
      ('recapiti', () => _modificaSezione('recapiti')),
      ('dati sanitari', () => _modificaSezione('sanitari')),
      ('cambia stato', () => _azione('Cambia stato')),
      ('età fertile', () => _azione('Verifica età fertile')),
      ('segno', () => _azione('Togli il segno «da rivedere»')),
    ]) {
      testWidgets('$nome: nessun contenuto fuori posto', (tester) async {
        await _apri(tester, scala: 150, letture: _due(piena));

        await _tocca(tester, apre());
        if (nome == 'cambia stato') {
          await _scegli(tester, 'Stato', 'Non attivo');
        }

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

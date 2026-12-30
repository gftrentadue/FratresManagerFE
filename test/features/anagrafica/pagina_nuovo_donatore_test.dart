import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import '../accesso/prova_app.dart';
import 'dati_prova.dart';

const _crea = 'POST /donatori';
const _comuni = 'GET /comuni';
const _codice = 'ZZZAAA80A01Z001Z';
const _titoloAbbandono = 'Abbandonare l\'inserimento?';
const _titoloIncerto = 'Non so se la scheda è stata creata';

/// La risposta di un inserimento riuscito.
Risponde _creata([int matricola = 40]) => Risponde.json({
  'id': idDonatore(matricola),
  'versione': 1,
  'matricola': matricola,
}, stato: 201);

Map<String, List<Esito>> _lettura(int matricola) => {
  'GET /donatori/${idDonatore(matricola)}': [
    Risponde.json(schedaJson(matricola: matricola)),
  ],
};

Risponde get _dueComuni => Risponde.json([
  {'codice_catastale': 'X001', 'nome': 'Comune di Prova'},
  {'codice_catastale': 'X002', 'nome': 'Comune di Prova'},
]);

Future<(ProviderContainer, ServerPerPercorso)> _apri(
  WidgetTester tester, {
  String ruolo = 'LIVELLO_1',
  int scala = 100,
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    'POST /accesso': [
      Risponde.json(rispostaAccesso(ruolo: ruolo, scalaTesto: scala)),
    ],
    'POST /accesso/uscita': [Risponde.json(<String, Object?>{})],
    ...altri,
  });
  final c = await apriApp(tester, server);
  await accediDalModulo(tester);
  c.read(routerProvider).go(percorsoNuovoDonatore);
  await lascia(tester);
  return (c, server);
}

String _percorso(ProviderContainer c) =>
    c.read(routerProvider).routeInformationProvider.value.uri.toString();

Finder _campo(String etichetta) =>
    find.widgetWithText(TextFormField, etichetta);

String _testo(WidgetTester tester, String etichetta) => tester
    .widget<EditableText>(
      find.descendant(
        of: _campo(etichetta),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.ensureVisible(cosa);
  await tester.pump();
  await tester.tap(cosa);
  await lascia(tester);
}

Finder get _creaPulsante => find.widgetWithText(FilledButton, 'Crea');
Finder get _riprova => find.widgetWithText(FilledButton, 'Riprova');
Finder get _indietro => find.widgetWithText(OutlinedButton, 'Indietro');
Finder get _voceDonatori => find.descendant(
  of: find.byType(NavigationRail),
  matching: find.text('Donatori'),
);

Future<void> _obbligatori(WidgetTester tester) async {
  await scrivi(tester, _campo('Cognome'), 'Prova');
  await scrivi(tester, _campo('Nome'), 'Anna');
  await scrivi(tester, _campo('Codice fiscale'), _codice);
}

/// Sceglie [voce] dall'elenco a discesa [etichetta].
Future<void> _scegli(WidgetTester tester, String etichetta, String voce) async {
  await _tocca(tester, find.byKey(ValueKey(etichetta)));
  await tester.tap(find.text(voce).last);
  await lascia(tester);
}

Future<void> _scriviComune(
  WidgetTester tester,
  String etichetta,
  String testo,
) async {
  await tester.ensureVisible(_campo(etichetta));
  await tester.pump();
  await tester.enterText(_campo(etichetta), testo);
  await lascia(tester);
}

Map<String, Object?> _corpo(ServerPerPercorso server) =>
    {...server.richiesteA(_crea).single.corpo! as Map<String, Object?>}
      ..remove('ora_modifica');

void main() {
  testWidgets('senza gli obbligatori non parte niente', (tester) async {
    final (_, server) = await _apri(tester);
    expect(find.text('Scrivi il cognome.'), findsNothing);

    await _tocca(tester, _creaPulsante);

    expect(find.text('Scrivi il cognome.'), findsOneWidget);
    expect(find.text('Scrivi il nome.'), findsOneWidget);
    expect(find.text('Scrivi il codice fiscale.'), findsOneWidget);
    expect(server.richiesteA(_crea), isEmpty);
  });

  testWidgets('con i soli obbligatori si crea, e la scheda dice la matricola', (
    tester,
  ) async {
    final (c, server) = await _apri(
      tester,
      altri: {
        _crea: [_creata()],
        ..._lettura(40),
      },
    );
    await _obbligatori(tester);

    await _tocca(tester, _creaPulsante);

    expect(_corpo(server), {
      'cognome': 'Prova',
      'nome': 'Anna',
      'codice_fiscale': _codice,
    });
    expect(_percorso(c), percorsoScheda(idDonatore(40)));
    expect(find.text('Matricola assegnata: 40'), findsOneWidget);
    expect(find.text(_titoloAbbandono), findsNothing);
  });

  testWidgets('date, elenchi, età fertile e giorni vanno nel corpo', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      altri: {
        _crea: [_creata()],
        _comuni: [_dueComuni],
        ..._lettura(40),
      },
    );
    await _obbligatori(tester);
    await _scegli(tester, 'Sesso', 'Femmina');
    await scrivi(tester, _campo('Data di nascita'), '5/2/1980');
    await _scriviComune(tester, 'Comune di nascita', 'com');
    // Due omonimi: li distingue il codice.
    await _tocca(tester, find.text('Comune di Prova (X002)'));
    expect(find.text('Codice catastale: X002'), findsOneWidget);
    await scrivi(tester, _campo('Telefono'), '000 111');
    await _scegli(tester, 'Gruppo sanguigno', 'AB');
    await _scegli(tester, 'Fattore RH', 'Negativo');
    await _scegli(tester, 'Età fertile', 'No');
    await _tocca(tester, find.text('Lunedì'));
    await _tocca(tester, find.text('Sabato'));

    await _tocca(tester, _creaPulsante);

    expect(_corpo(server), {
      'cognome': 'Prova',
      'nome': 'Anna',
      'codice_fiscale': _codice,
      'sesso': 'F',
      'data_nascita': '1980-02-05',
      'luogo_nascita_codice': 'X002',
      'telefono': '000 111',
      'gruppo_sanguigno': 'AB',
      'fattore_rh': '-',
      'eta_fertile': false,
      'giorni_preferiti': 33,
    });
  });

  testWidgets('«Solo weekend» riempie le caselle', (tester) async {
    await _apri(tester);

    await _tocca(tester, find.widgetWithText(OutlinedButton, 'Solo weekend'));
    expect(find.text('Preferiti: Solo weekend'), findsOneWidget);

    await _tocca(tester, find.widgetWithText(OutlinedButton, 'Tutti'));
    expect(find.text('Preferiti: Tutti i giorni'), findsOneWidget);
  });

  testWidgets('l\'età fertile c\'è solo per le donne e non resta', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      altri: {
        _crea: [_creata()],
        ..._lettura(40),
      },
    );
    expect(find.byKey(const ValueKey('Età fertile')), findsNothing);
    await _obbligatori(tester);
    await _scegli(tester, 'Sesso', 'Femmina');
    await _scegli(tester, 'Età fertile', 'Sì');
    await _scegli(tester, 'Sesso', 'Maschio');
    expect(find.byKey(const ValueKey('Età fertile')), findsNothing);
    await _scegli(tester, 'Sesso', 'Femmina');

    await _tocca(tester, _creaPulsante);

    expect(_corpo(server).containsKey('eta_fertile'), isFalse);
  });

  group('età fertile (DFE-91)', () {
    const consigliato = 'Consigliato: SÌ (meno di 48 anni).';
    const daVerificare = 'Da verificare alla prima occasione.';
    const senzaData =
        'Manca la data di nascita: da verificare alla prima occasione.';
    const verificata = 'Risulterà verificata oggi';

    /// Una nascita di [anni] anni fa, qualunque giorno sia oggi.
    String natoDa(int anni) => '1/1/${DateTime.now().year - anni}';

    String? mostrata(WidgetTester tester) {
      final voce = tester
          .widget<DropdownButton<bool?>>(
            find.descendant(
              of: find.byKey(const ValueKey('Età fertile')),
              matching: find.byType(DropdownButton<bool?>),
            ),
          )
          .value;
      return switch (voce) {
        true => 'Sì',
        false => 'No',
        null => null,
      };
    }

    Future<ServerPerPercorso> donna(WidgetTester tester) async {
      final (_, server) = await _apri(
        tester,
        altri: {
          _crea: [_creata()],
          ..._lettura(40),
        },
      );
      await _obbligatori(tester);
      await _scegli(tester, 'Sesso', 'Femmina');
      return server;
    }

    Future<void> nata(WidgetTester tester, String data) async {
      await scrivi(tester, _campo('Data di nascita'), data);
      await lascia(tester);
    }

    testWidgets('il campo segue la data di nascita', (tester) async {
      await donna(tester);
      expect(find.text(senzaData), findsOneWidget);
      expect(mostrata(tester), isNull);

      await nata(tester, natoDa(30));
      expect(find.text(consigliato), findsOneWidget);
      expect(mostrata(tester), 'Sì');

      await nata(tester, natoDa(60));
      expect(find.text(daVerificare), findsOneWidget);
      expect(mostrata(tester), isNull);

      // Una data scritta a metà non vale.
      await nata(tester, '1/1/19');
      expect(find.text(senzaData), findsOneWidget);
    });

    testWidgets('sotto i 48 anni il «Sì» mostrato non si invia', (
      tester,
    ) async {
      final server = await donna(tester);
      await nata(tester, natoDa(30));
      // Prima «No», poi di nuovo «Sì»: la scelta di prima non resta.
      await _scegli(tester, 'Età fertile', 'No');
      await _scegli(tester, 'Età fertile', 'Sì');
      expect(mostrata(tester), 'Sì');
      expect(find.text(consigliato), findsOneWidget);

      await _tocca(tester, _creaPulsante);

      expect(_corpo(server).containsKey('eta_fertile'), isFalse);
    });

    testWidgets('sotto i 48 anni il «No» si invia', (tester) async {
      final server = await donna(tester);
      await nata(tester, natoDa(30));
      await _scegli(tester, 'Età fertile', 'No');
      expect(find.text(verificata), findsOneWidget);

      await _tocca(tester, _creaPulsante);

      expect(_corpo(server)['eta_fertile'], isFalse);
    });

    testWidgets('dai 48 anni anche il «Sì» scelto si invia', (tester) async {
      final server = await donna(tester);
      await nata(tester, natoDa(60));
      await _scegli(tester, 'Età fertile', 'Sì');
      expect(find.text(verificata), findsOneWidget);

      await _tocca(tester, _creaPulsante);

      expect(_corpo(server)['eta_fertile'], isTrue);
    });

    testWidgets('un «Sì» scelto senza data non parte se poi è sotto i 48', (
      tester,
    ) async {
      final server = await donna(tester);
      await _scegli(tester, 'Età fertile', 'Sì');
      expect(find.text(verificata), findsOneWidget);

      await nata(tester, natoDa(30));
      expect(find.text(consigliato), findsOneWidget);
      await _tocca(tester, _creaPulsante);

      expect(_corpo(server).containsKey('eta_fertile'), isFalse);
    });
  });

  testWidgets('il comune di nascita va scelto dall\'elenco', (tester) async {
    final (_, server) = await _apri(
      tester,
      altri: {
        _crea: [_creata()],
        _comuni: [_dueComuni, _dueComuni],
        ..._lettura(40),
      },
    );
    await _obbligatori(tester);
    await _scriviComune(tester, 'Comune di nascita', 'Comune di Prova');

    await _tocca(tester, _creaPulsante);
    expect(find.text('Scegli il comune dall\'elenco.'), findsOneWidget);
    expect(server.richiesteA(_crea), isEmpty);

    // Con le frecce e Invio.
    await _tocca(tester, _campo('Comune di nascita'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await lascia(tester);
    expect(find.text('Codice catastale: X002'), findsOneWidget);
    expect(find.text('Scegli il comune dall\'elenco.'), findsNothing);

    // Cambiando il testo la scelta non vale più.
    await _scriviComune(tester, 'Comune di nascita', 'Comune di Prov');
    expect(find.text('Codice catastale: X002'), findsNothing);
    await _tocca(tester, _creaPulsante);
    expect(server.richiesteA(_crea), isEmpty);
  });

  testWidgets('i comuni si chiedono dopo 2 lettere, una volta per testo', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      altri: {
        _comuni: [Risponde.json(<Object?>[])],
      },
    );
    await _scriviComune(tester, 'Comune di nascita', 'z');
    expect(server.richiesteA(_comuni), isEmpty);

    await _scriviComune(tester, 'Comune di nascita', 'zz');
    expect(server.richiesteA(_comuni).single.uri.queryParameters, {
      'cerca': 'zz',
    });
    expect(find.text('Nessun comune trovato.'), findsOneWidget);
  });

  testWidgets('se nessun comune si trova, l\'errore dice come andare avanti', (
    tester,
  ) async {
    const nessuno =
        'Nessun comune trovato: correggi il nome o lascia il campo vuoto.';
    final (_, server) = await _apri(
      tester,
      altri: {
        _crea: [_creata()],
        _comuni: [Risponde.json(<Object?>[]), Risponde.json(<Object?>[])],
        ..._lettura(40),
      },
    );
    await _obbligatori(tester);
    await _scriviComune(tester, 'Comune di nascita', 'Zzz');
    await _tocca(tester, _creaPulsante);

    expect(find.text(nessuno), findsOneWidget);
    expect(find.text('Scegli il comune dall\'elenco.'), findsNothing);
    expect(server.richiesteA(_crea), isEmpty);

    // Con un testo nuovo l'errore segue la risposta, arrivata dopo.
    await _scriviComune(tester, 'Comune di nascita', 'Yyy');
    expect(server.richiesteA(_comuni), hasLength(2));
    expect(find.text(nessuno), findsOneWidget);

    await _scriviComune(tester, 'Comune di nascita', '');
    await _tocca(tester, _creaPulsante);
    expect(_corpo(server).containsKey('luogo_nascita_codice'), isFalse);
  });

  testWidgets('se l\'elenco non risponde, l\'errore dice come andare avanti', (
    tester,
  ) async {
    await _apri(
      tester,
      altri: {
        _comuni: [Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE')],
      },
    );
    await _obbligatori(tester);
    await _scriviComune(tester, 'Comune di nascita', 'Zzz');
    await _tocca(tester, _creaPulsante);

    expect(
      find.text(
        'Elenco dei comuni non disponibile: modifica il testo o lascia il '
        'campo vuoto.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('la residenza è testo libero, anche se l\'elenco non risponde', (
    tester,
  ) async {
    final (_, server) = await _apri(
      tester,
      altri: {
        _crea: [_creata()],
        _comuni: [Risponde.errore(503, 'DATABASE_NON_RAGGIUNGIBILE')],
        ..._lettura(40),
      },
    );
    await _obbligatori(tester);
    await _scriviComune(tester, 'Comune di residenza', 'Frazione inventata');
    expect(
      find.textContaining('Elenco dei comuni non disponibile'),
      findsOneWidget,
    );

    await _tocca(tester, _creaPulsante);

    expect(_corpo(server)['comune_residenza'], 'Frazione inventata');
  });

  testWidgets('dopo un rifiuto si corregge, e parte un invio nuovo', (
    tester,
  ) async {
    final (c, server) = await _apri(
      tester,
      altri: {
        _crea: [
          Risponde.errore(
            422,
            'CODICE_FISCALE_NON_VALIDO',
            messaggio: 'Il codice fiscale non è valido.',
          ),
          _creata(),
        ],
        ..._lettura(40),
      },
    );
    await _obbligatori(tester);
    await _tocca(tester, _creaPulsante);

    expect(find.text('Il codice fiscale non è valido.'), findsOneWidget);
    expect(tester.widget<TextFormField>(_campo('Cognome')).enabled, isTrue);
    const corretto = 'ZZZAAA80A01Z001A';
    await scrivi(tester, _campo('Codice fiscale'), corretto);
    // Il campo si riporta in vista: si aspetta prima di scorrere al pulsante.
    await lascia(tester);
    await _tocca(tester, _creaPulsante);

    final inviate = server.richiesteA(_crea);
    expect(inviate, hasLength(2));
    expect(
      (inviate.last.corpo! as Map<String, Object?>)['codice_fiscale'],
      corretto,
    );
    expect(
      inviate.last.intestazione('X-Operazione'),
      isNot(inviate.first.intestazione('X-Operazione')),
    );
    expect(_percorso(c), percorsoScheda(idDonatore(40)));
  });

  group('codice fiscale già presente', () {
    Risponde doppio([Object? dettagli]) => Risponde.errore(
      409,
      'CODICE_FISCALE_GIA_PRESENTE',
      messaggio: 'Codice fiscale già presente: matricola 7.',
      dettagli: dettagli,
    );

    testWidgets('«Apri la scheda» chiede conferma, perché si perde il modulo', (
      tester,
    ) async {
      final (c, server) = await _apri(
        tester,
        altri: {
          _crea: [
            doppio([
              {'id': idDonatore(7), 'matricola': 7},
            ]),
          ],
          ..._lettura(7),
        },
      );
      await _obbligatori(tester);
      await _tocca(tester, _creaPulsante);

      expect(
        find.text('Codice fiscale già presente: matricola 7.'),
        findsOneWidget,
      );
      // Un errore chiaro: si corregge.
      expect(_creaPulsante, findsOneWidget);
      final apri = find.widgetWithText(OutlinedButton, 'Apri la scheda');
      await _tocca(tester, apri);
      expect(find.text(_titoloAbbandono), findsOneWidget);
      await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));
      expect(_percorso(c), percorsoNuovoDonatore);
      expect(_testo(tester, 'Cognome'), 'Prova');

      await _tocca(tester, apri);
      await _tocca(
        tester,
        find.widgetWithText(FilledButton, 'Lascia la pagina'),
      );

      expect(_percorso(c), percorsoScheda(idDonatore(7)));
      expect(find.textContaining('Matricola assegnata'), findsNothing);
      expect(server.richiesteA(_crea), hasLength(1));
    });

    testWidgets('senza dettagli resta solo il messaggio', (tester) async {
      await _apri(
        tester,
        altri: {
          _crea: [doppio()],
        },
      );
      await _obbligatori(tester);
      await _tocca(tester, _creaPulsante);

      expect(
        find.text('Codice fiscale già presente: matricola 7.'),
        findsOneWidget,
      );
      expect(find.text('Apri la scheda'), findsNothing);
    });
  });

  group('esito incerto', () {
    List<Esito> treCadute() => [
      Fallisce.connessione(),
      Fallisce.connessione(),
      Fallisce.connessione(),
    ];

    testWidgets('campi bloccati, e «Riprova» ripete la stessa operazione', (
      tester,
    ) async {
      final (c, server) = await _apri(
        tester,
        altri: {
          _crea: [...treCadute(), _creata()],
          ..._lettura(40),
        },
      );
      await _obbligatori(tester);
      await _tocca(tester, _creaPulsante);
      await avanza(tester, const Duration(seconds: 5));

      expect(find.textContaining('senza duplicarla'), findsOneWidget);
      expect(tester.widget<TextFormField>(_campo('Cognome')).enabled, isFalse);
      expect(
        tester.widget<TextFormField>(_campo('Comune di nascita')).enabled,
        isFalse,
      );
      expect(
        tester.widgetList<Checkbox>(find.byType(Checkbox)).first.onChanged,
        isNull,
      );

      await _tocca(tester, _riprova);

      final inviate = server.richiesteA(_crea);
      expect(inviate, hasLength(4));
      expect(
        inviate.map((r) => r.intestazione('X-Operazione')).toSet(),
        hasLength(1),
      );
      expect(inviate.last.corpo, inviate.first.corpo);
      expect(_percorso(c), percorsoScheda(idDonatore(40)));
    });

    testWidgets('andandosene si dice di cercare il donatore', (tester) async {
      final (c, _) = await _apri(tester, altri: {_crea: treCadute()});
      await _obbligatori(tester);
      await _tocca(tester, _creaPulsante);
      await avanza(tester, const Duration(seconds: 5));

      await _tocca(tester, _indietro);

      expect(find.text(_titoloIncerto), findsOneWidget);
      await _tocca(
        tester,
        find.widgetWithText(FilledButton, 'Lascia la pagina'),
      );
      expect(_percorso(c), percorsoDonatori);
    });
  });

  group('lasciando la pagina (DFE-81)', () {
    testWidgets('senza niente di scritto non si chiede', (tester) async {
      final (c, _) = await _apri(tester);

      await _tocca(tester, _voceDonatori);

      expect(find.text(_titoloAbbandono), findsNothing);
      expect(_percorso(c), percorsoDonatori);
    });

    testWidgets('senza niente di scritto «Indietro» non chiede', (
      tester,
    ) async {
      final (c, _) = await _apri(tester);

      await _tocca(tester, _indietro);

      expect(find.byType(AlertDialog), findsNothing);
      expect(_percorso(c), percorsoDonatori);
    });

    testWidgets('dal menu si chiede, ogni volta', (tester) async {
      final (c, _) = await _apri(tester);
      await scrivi(tester, _campo('Cognome'), 'Prova');

      for (var volta = 0; volta < 2; volta++) {
        await _tocca(tester, _voceDonatori);
        expect(find.text(_titoloAbbandono), findsOneWidget);
        await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));
        expect(_percorso(c), percorsoNuovoDonatore);
        expect(_testo(tester, 'Cognome'), 'Prova');
      }

      await _tocca(tester, _indietro);
      await _tocca(
        tester,
        find.widgetWithText(FilledButton, 'Lascia la pagina'),
      );
      expect(_percorso(c), percorsoDonatori);

      // Tornando, il modulo è vuoto.
      c.read(routerProvider).go(percorsoNuovoDonatore);
      await lascia(tester);
      expect(_testo(tester, 'Cognome'), isEmpty);
    });

    testWidgets('anche un elenco o una casella contano', (tester) async {
      await _apri(tester);
      await _tocca(tester, find.text('Lunedì'));

      await _tocca(tester, _indietro);

      expect(find.text(_titoloAbbandono), findsOneWidget);
    });

    testWidgets('«Esci» chiede prima di chiudere la sessione', (tester) async {
      final (c, server) = await _apri(tester);
      await scrivi(tester, _campo('Cognome'), 'Prova');

      await _tocca(tester, paginaProtetta());
      expect(find.text(_titoloAbbandono), findsOneWidget);
      await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));
      expect(c.read(sessioneProvider), isNotNull);
      expect(server.richiesteA('POST /accesso/uscita'), isEmpty);

      await _tocca(tester, paginaProtetta());
      await _tocca(tester, find.widgetWithText(FilledButton, 'Esci comunque'));
      expect(c.read(sessioneProvider), isNull);
      expect(find.text(_titoloAbbandono), findsNothing);
      expect(_percorso(c), percorsoAccesso);
    });

    testWidgets('la «X» chiede, e con «Resta» non chiude', (tester) async {
      final (c, _) = await _apri(tester);
      await scrivi(tester, _campo('Cognome'), 'Prova');

      final prima = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);
      expect(find.text(_titoloAbbandono), findsOneWidget);
      await _tocca(tester, find.widgetWithText(TextButton, 'Resta'));
      expect(await prima, AppExitResponse.cancel);
      expect(c.read(sessioneProvider), isNotNull);

      final seconda = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);
      await _tocca(
        tester,
        find.widgetWithText(FilledButton, 'Chiudi comunque'),
      );
      expect(await seconda, AppExitResponse.exit);
    });

    testWidgets('senza collegamento la «X» chiude subito, anche con dati '
        'scritti (DFE-92)', (tester) async {
      final (_, server) = await _apri(tester);
      await scrivi(tester, _campo('Cognome'), 'Prova');
      for (var i = 0; i < 6; i++) {
        server.programma('GET /stato', Fallisce.connessione());
      }
      await avanza(tester, const Duration(seconds: 12));
      expect(find.text('Server non raggiungibile'), findsOneWidget);

      AppExitResponse? esito;
      unawaited(
        WidgetsBinding.instance.handleRequestAppExit().then((r) => esito = r),
      );
      await lascia(tester);

      expect(find.text(_titoloAbbandono), findsNothing);
      expect(esito, AppExitResponse.exit);
    });

    testWidgets('con la domanda aperta la «X» non ne apre un\'altra', (
      tester,
    ) async {
      await _apri(tester);
      await scrivi(tester, _campo('Cognome'), 'Prova');
      await _tocca(tester, _voceDonatori);

      final risposta = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);

      expect(await risposta, AppExitResponse.cancel);
      expect(find.text(_titoloAbbandono), findsOneWidget);
    });

    testWidgets('durante l\'invio non si va, e la «X» fa una domanda sola', (
      tester,
    ) async {
      final attesa = Completer<Esito>();
      final (c, _) = await _apri(
        tester,
        altri: {
          _crea: [Attende(attesa.future)],
          ..._lettura(40),
        },
      );
      await _obbligatori(tester);
      await _tocca(tester, _creaPulsante);

      expect(tester.widget<OutlinedButton>(_indietro).onPressed, isNull);
      await _tocca(tester, _voceDonatori);
      expect(_percorso(c), percorsoNuovoDonatore);
      expect(find.byType(AlertDialog), findsNothing);

      final chiusura = WidgetsBinding.instance.handleRequestAppExit();
      await lascia(tester);
      expect(find.text('C\'è un\'operazione in corso'), findsOneWidget);
      expect(find.text(_titoloAbbandono), findsNothing);

      // L'esito arriva: la domanda si chiude da sola e si vede la scheda.
      attesa.complete(_creata());
      await lascia(tester);
      expect(await chiusura, AppExitResponse.cancel);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Matricola assegnata: 40'), findsOneWidget);
    });

    testWidgets('a sessione finita si va al login senza domande', (
      tester,
    ) async {
      final attesa = Completer<Esito>();
      final (c, _) = await _apri(
        tester,
        altri: {
          _comuni: [Attende(attesa.future)],
        },
      );
      await scrivi(tester, _campo('Cognome'), 'Prova');
      await _scriviComune(tester, 'Comune di nascita', 'com');
      await _tocca(tester, _voceDonatori);
      expect(find.text(_titoloAbbandono), findsOneWidget);

      attesa.complete(Risponde.errore(401, 'NON_AUTENTICATO'));
      await lascia(tester);

      expect(c.read(sessioneProvider), isNull);
      expect(find.text(_titoloAbbandono), findsNothing);
      expect(_percorso(c), percorsoAccesso);
    });
  });

  testWidgets('L2 inserisce, a 150 % in 1280×720 senza uscire dalla pagina', (
    tester,
  ) async {
    await _apri(
      tester,
      ruolo: 'LIVELLO_2',
      scala: 150,
      altri: {
        _crea: [
          Risponde.errore(
            409,
            'CODICE_FISCALE_GIA_PRESENTE',
            messaggio: 'Codice fiscale già presente: matricola 7.',
            dettagli: [
              {'id': idDonatore(7), 'matricola': 7},
            ],
          ),
        ],
        _comuni: [_dueComuni],
      },
    );
    await _tocca(tester, _creaPulsante);
    await _obbligatori(tester);
    await _scegli(tester, 'Sesso', 'Femmina');
    await _scegli(tester, 'Età fertile', 'Sì');
    await _scriviComune(tester, 'Comune di nascita', 'com');
    await _tocca(tester, find.text('Comune di Prova (X001)'));

    await _tocca(tester, _creaPulsante);

    expect(find.text('Apri la scheda'), findsOneWidget);
  });

  testWidgets('cambiare la dimensione del testo non fa domande', (
    tester,
  ) async {
    await _apri(
      tester,
      altri: {
        'PUT /accesso/scala-testo': [
          Risponde.json({'scala_testo': 115}),
        ],
      },
    );
    await scrivi(tester, _campo('Cognome'), 'Prova');

    await premiScorciatoia(tester, LogicalKeyboardKey.numpadAdd);
    await avanza(tester, const Duration(seconds: 2));

    expect(find.byType(AlertDialog), findsNothing);
    expect(_testo(tester, 'Cognome'), 'Prova');
  });
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/app.dart';
import 'package:fratres_manager/core/interfaccia/riquadro_messaggio.dart';
import 'package:fratres_manager/core/interfaccia/testo_date.dart';
import 'package:fratres_manager/core/navigazione/voci_menu.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/server_finto.dart';
import '../../sessione_prova.dart';
import '../accesso/prova_app.dart';
import 'dati_prova.dart';

final _id = idDonatore(12);
final _lettura = 'GET /donatori/$_id';

Risponde _ok(Map<String, Object?> scheda) => Risponde.json(scheda);

/// La scheda di base con [campi] al posto di quelli predefiniti.
Risponde _con(Map<String, Object?> campi) => _ok({...schedaJson(), ...campi});

Future<(ProviderContainer, ServerPerPercorso)> _apri(
  WidgetTester tester,
  List<Esito> letture, {
  String ruolo = 'LIVELLO_1',
  int scala = 100,
  Map<String, List<Esito>> altri = const {},
}) async {
  final server = ServerPerPercorso({
    'POST /accesso': [
      Risponde.json(rispostaAccesso(ruolo: ruolo, scalaTesto: scala)),
    ],
    _lettura: letture,
    ...altri,
  });
  final c = await apriApp(tester, server);
  await accediDalModulo(tester);
  c.read(routerProvider).go(percorsoScheda(_id));
  await lascia(tester);
  return (c, server);
}

String _percorso(ProviderContainer c) =>
    c.read(routerProvider).routeInformationProvider.value.uri.toString();

/// Il valore scritto accanto all'etichetta di un campo.
String _campo(WidgetTester tester, String etichetta) {
  final riga = find
      .ancestor(of: find.text(etichetta), matching: find.byType(MergeSemantics))
      .first;
  return tester
      .widgetList<Text>(find.descendant(of: riga, matching: find.byType(Text)))
      .last
      .data!;
}

Future<void> _tocca(WidgetTester tester, Finder cosa) async {
  await tester.ensureVisible(cosa);
  await tester.pump();
  await tester.tap(cosa);
  await lascia(tester);
}

Finder get _aggiorna => find.widgetWithText(OutlinedButton, 'Aggiorna');
Finder get _riprova => find.widgetWithText(OutlinedButton, 'Riprova');
Finder get _registro =>
    find.widgetWithText(OutlinedButton, 'Modifiche nel registro');
Finder get _apriLaScheda => find.widgetWithText(FilledButton, 'Apri la scheda');

const _datiVecchi = 'I dati qui sotto sono dell\'ultima lettura riuscita.';

void main() {
  testWidgets('una scheda piena mostra tutte le sezioni', (tester) async {
    final (_, server) = await _apri(tester, [
      _con({
        'sesso': 'F',
        'data_nascita': '1958-04-09',
        'luogo_nascita_codice': 'X001',
        'luogo_nascita': 'Comune di Prova',
        'codice_fiscale': 'ZZZAAA58D49X001Z',
        'indirizzo': 'Via di Prova',
        'civico': '7',
        'cap': '00000',
        'comune_residenza': 'Borgo di Prova',
        'telefono': '000 111',
        'telefono_2': '000 222',
        'telefono_da_verificare': true,
        'email': 'anna.prova@example.com',
        'gruppo_sanguigno': 'AB',
        'fattore_rh': '-',
        'benemerito': true,
        'eta_fertile': false,
        'eta_fertile_verificata_il': '2025-06-01',
        'segno_65_anni': true,
        'giorni_preferiti': 96,
        'preferenze_contatto': 'Dopo le 18',
        'consenso_privacy_il': '2025-01-15',
        'da_rivedere': 'Controllo di prova',
        'note': 'Nota della scheda',
        'periodi': [periodoJson(note: 'Nota del periodo')],
        'donazioni': [
          donazioneJson(note: 'Nota della donazione'),
          donazioneJson(
            data: '2001-02-03',
            tipo: 'Globuli bianchi',
            centro: null,
            fonte: 'MIGRAZIONE',
            conteggiata: false,
          ),
        ],
        'consensi': [
          consensoJson(),
          consensoJson(
            canale: 'EMAIL',
            tipo: 'ASSEMBLEA',
            stato: 'NO',
            raccoltoIl: null,
            modo: null,
          ),
        ],
        'segnalazioni': [
          segnalazioneJson(),
          segnalazioneJson(
            tipo: 'ETA_60',
            gestitaIl: '2026-03-05T09:00:00+01:00',
            nota: 'Nota dell\'avviso',
          ),
        ],
      }),
    ]);

    expect(server.richiesteA(_lettura), hasLength(1));
    expect(find.text('Prova Anna'), findsOneWidget);
    expect(find.text('Matricola 12'), findsOneWidget);
    for (final segno in [
      '65 anni',
      'telefono da verificare',
      'benemerito',
      'da rivedere: Controllo di prova',
      'non conteggiata',
      'in corso',
    ]) {
      expect(find.text(segno), findsOneWidget, reason: segno);
    }
    for (final sezione in [
      'Anagrafica',
      'Recapiti',
      'Dati sanitari e preferenze',
      'Consensi',
      'Periodi di non disponibilità',
      'Avvisi',
    ]) {
      expect(find.text(sezione), findsOneWidget, reason: sezione);
    }
    // Il titolo della sezione e il tipo di consenso.
    expect(find.text('Donazioni'), findsNWidgets(2));
    expect(_campo(tester, 'Sesso'), 'Femmina');
    expect(_campo(tester, 'Data di nascita'), '09/04/1958');
    expect(_campo(tester, 'Luogo di nascita'), 'Comune di Prova');
    expect(_campo(tester, 'Codice fiscale'), 'ZZZAAA58D49X001Z');
    expect(_campo(tester, 'Indirizzo'), 'Via di Prova, 7');
    expect(_campo(tester, 'Comune di residenza'), 'Borgo di Prova');
    expect(_campo(tester, 'Secondo telefono'), '000 222');
    expect(_campo(tester, 'Data del consenso privacy'), '15/01/2025');
    expect(_campo(tester, 'Gruppo sanguigno'), 'AB');
    expect(_campo(tester, 'Fattore RH'), 'Negativo');
    expect(_campo(tester, 'Età fertile'), 'No');
    expect(_campo(tester, 'Ultima verifica dell\'età fertile'), '01/06/2025');
    expect(_campo(tester, 'Giorni preferiti'), 'Solo weekend');
    expect(_campo(tester, 'Preferenze di contatto'), 'Dopo le 18');
    expect(_campo(tester, 'Note'), 'Nota della scheda');

    // La griglia: 4 tipi per 2 mezzi, due caselle registrate.
    expect(find.text('Sì, 03/02/2026, modulo'), findsOneWidget);
    // Il consenso negato e l'età fertile.
    expect(find.text('No'), findsNWidgets(2));
    expect(find.text('Non raccolto'), findsNWidgets(6));

    for (final testo in [
      'Motivo di prova',
      'Sanitario',
      'Nota del periodo',
      '31/12/2999',
      'Sede di prova',
      'Giornata di raccolta',
      'Archivio di Access',
      'Nota della donazione',
      '03/02/2001',
      'Compiuti 65 anni',
      'Da gestire',
      'Compiuti 60 anni',
      '05/03/2026',
      'Nota dell\'avviso',
    ]) {
      expect(find.text(testo), findsOneWidget, reason: testo);
    }
  });

  testWidgets('una scheda vuota: trattini e frasi, niente età fertile per gli '
      'altri', (tester) async {
    await _apri(tester, [
      _con({'sesso': 'M'}),
    ]);

    for (final etichetta in [
      'Data di nascita',
      'Luogo di nascita',
      'Codice fiscale',
      'Indirizzo',
      'CAP',
      'Telefono',
      'Email',
      'Data del consenso privacy',
      'Gruppo sanguigno',
      'Fattore RH',
      'Preferenze di contatto',
      'Note',
    ]) {
      expect(_campo(tester, etichetta), '—', reason: etichetta);
    }
    expect(_campo(tester, 'Giorni preferiti'), 'Tutti i giorni');
    expect(find.text('Età fertile'), findsNothing);
    expect(find.text('Non raccolto'), findsNWidgets(8));
    expect(find.text('Nessun periodo registrato.'), findsOneWidget);
    expect(find.text('Nessuna donazione registrata.'), findsOneWidget);
    expect(find.text('Nessun avviso.'), findsOneWidget);
  });

  testWidgets('luogo di nascita: il testo di Access, o il codice', (
    tester,
  ) async {
    await _apri(tester, [
      _con({'luogo_nascita_testo': 'Paese di Access'}),
      _con({'luogo_nascita_codice': 'X001'}),
    ]);
    expect(_campo(tester, 'Luogo di nascita'), 'Paese di Access');

    await _tocca(tester, _aggiorna);
    expect(_campo(tester, 'Luogo di nascita'), 'X001');
  });

  group('stato mostrato', () {
    final sanitario = periodoJson(al: '2999-12-31');
    final casi = <String, (Map<String, Object?>, String)>{
      'attivo': ({}, 'Attivo'),
      'sospeso': (
        {
          'stato_mostrato': 'SOSPESO',
          'periodi': [sanitario],
        },
        'Sospeso fino al 31/12/2999',
      ),
      'sospeso senza il periodo (orologio del PC sbagliato)': (
        {'stato_mostrato': 'SOSPESO'},
        'Sospeso',
      ),
      'non attivo con il motivo': (
        {
          'stato': 'NON_ATTIVO',
          'stato_mostrato': 'NON_ATTIVO',
          'motivo_non_attivo': 'NON_VIENE_PIU',
        },
        'Non attivo: Non viene più',
      ),
      'non attivo migrato, senza motivo': (
        {'stato': 'NON_ATTIVO', 'stato_mostrato': 'NON_ATTIVO'},
        'Non attivo',
      ),
      'oltre i 70': (
        {'stato_mostrato': 'NON_ATTIVO', 'motivo_non_attivo': 'OLTRE_70_ANNI'},
        'Non attivo: Oltre i 70 anni',
      ),
      'non idoneo per sempre': (
        {
          'stato_mostrato': 'NON_ATTIVO',
          'motivo_non_attivo': 'NON_IDONEO_PERMANENTE',
        },
        'Non attivo: Non idoneo in modo permanente',
      ),
      'sconosciuto': ({'stato_mostrato': 'IN_PAUSA'}, 'IN_PAUSA'),
    };
    for (final MapEntry(:key, value: (campi, atteso)) in casi.entries) {
      testWidgets(key, (tester) async {
        await _apri(tester, [_con(campi)]);

        expect(_campo(tester, 'Stato'), atteso);
      });
    }

    testWidgets('un periodo personale in corso: «non disponibile fino al»', (
      tester,
    ) async {
      await _apri(tester, [
        _con({
          'periodi': [periodoJson(categoria: 'PERSONALE', al: '2998-05-04')],
        }),
      ]);

      expect(
        _campo(tester, 'Stato'),
        'Attivo, non disponibile fino al 04/05/2998',
      );
    });

    testWidgets('sospeso e lontano: le due date nello stesso campo', (
      tester,
    ) async {
      await _apri(tester, [
        _con({
          'stato_mostrato': 'SOSPESO',
          'periodi': [
            periodoJson(al: '2998-01-31'),
            periodoJson(categoria: 'PERSONALE', al: '2998-05-04'),
          ],
        }),
      ]);

      expect(
        _campo(tester, 'Stato'),
        'Sospeso fino al 31/01/2998, non disponibile fino al 04/05/2998',
      );
    });

    testWidgets('«fino al» e «in corso» seguono il giorno del Server', (
      tester,
    ) async {
      await _apri(tester, [
        _con({
          'oggi': '1990-06-01',
          'periodi': [
            periodoJson(
              categoria: 'PERSONALE',
              dal: '1990-01-01',
              al: '1990-12-31',
            ),
          ],
        }),
      ]);

      expect(
        _campo(tester, 'Stato'),
        'Attivo, non disponibile fino al 31/12/1990',
      );
      expect(find.text('in corso'), findsOneWidget);
    });

    testWidgets('un non attivo: solo stato e motivo, senza date né idoneità', (
      tester,
    ) async {
      await _apri(tester, [
        _con({
          'stato': 'NON_ATTIVO',
          'stato_mostrato': 'NON_ATTIVO',
          'motivo_non_attivo': 'NON_VIENE_PIU',
          'periodi': [periodoJson(categoria: 'PERSONALE', al: '2998-05-04')],
          'prima_data_utile': null,
          'motivo_nessuna_data': 'NON_ATTIVO',
          'idoneo_oggi': null,
          'ferma_oggi': <String>[],
        }),
      ]);

      expect(_campo(tester, 'Stato'), 'Non attivo: Non viene più');
      expect(find.textContaining('Prima data utile'), findsNothing);
      expect(find.textContaining('Idoneo oggi'), findsNothing);
    });
  });

  group('idoneo oggi', () {
    const etichetta = 'Idoneo oggi (sangue intero)';
    final casi = <String, (bool?, List<String>, String)>{
      'sì': (true, [], 'Sì'),
      'non calcolabile': (null, [], 'Non calcolabile'),
      'no, senza motivi': (false, [], 'No'),
      'nascita': (false, ['NASCITA_MANCANTE'], 'No: data di nascita mancante'),
      'età': (false, ['ETA'], 'No: età fuori dai limiti per donare'),
      'periodo': (
        false,
        ['PERIODO'],
        'No: periodo di non disponibilità in corso',
      ),
      'intervallo': (
        false,
        ['INTERVALLO'],
        'No: troppo poco tempo dall\'ultima donazione',
      ),
      'limite e un motivo nuovo': (
        false,
        ['LIMITE_ANNUO', 'ALTRO'],
        'No: limite annuo di donazioni raggiunto, ALTRO',
      ),
    };
    for (final MapEntry(:key, value: (idoneo, ferma, atteso)) in casi.entries) {
      testWidgets(key, (tester) async {
        await _apri(tester, [
          _con({'idoneo_oggi': idoneo, 'ferma_oggi': ferma}),
        ]);

        expect(_campo(tester, etichetta), atteso);
      });
    }
  });

  group('prima data utile', () {
    const etichetta = 'Prima data utile (sangue intero)';
    final casi = <String, (String?, String?, String)>{
      'una data': ('2027-04-02', null, '02/04/2027'),
      'oltre l\'età': (null, 'ETA', 'Nessuna: oltre il limite di età'),
      'senza nascita': (
        null,
        'NASCITA_MANCANTE',
        'Nessuna: data di nascita mancante',
      ),
      'regole incoerenti': (
        null,
        'REGOLE_INCOERENTI',
        'Non calcolabile: le regole di idoneità sono incoerenti. '
            'Avvisare l\'amministratore di sistema.',
      ),
    };
    for (final MapEntry(:key, value: (data, motivo, atteso)) in casi.entries) {
      testWidgets(key, (tester) async {
        await _apri(tester, [
          _con({'prima_data_utile': data, 'motivo_nessuna_data': motivo}),
        ]);

        expect(_campo(tester, etichetta), atteso);
      });
    }
  });

  testWidgets('i segni di nascita mancante ed età fertile da verificare', (
    tester,
  ) async {
    await _apri(tester, [
      _con({'data_nascita_mancante': true, 'eta_fertile_da_verificare': true}),
    ]);

    expect(find.text('data di nascita mancante'), findsOneWidget);
    expect(find.text('età fertile da verificare'), findsOneWidget);
  });

  testWidgets('i valori che il client non conosce si mostrano come arrivano', (
    tester,
  ) async {
    await _apri(tester, [
      _con({
        'sesso': 'X',
        'gruppo_sanguigno': 'H',
        'fattore_rh': '?',
        'periodi': [periodoJson(categoria: 'CATEGORIA_NUOVA')],
        'donazioni': [donazioneJson(fonte: 'FONTE_NUOVA')],
        'consensi': [
          consensoJson(canale: 'SMS', tipo: 'SONDAGGI', stato: 'FORSE'),
        ],
        'segnalazioni': [segnalazioneJson(tipo: 'AVVISO_NUOVO')],
      }),
    ]);

    expect(_campo(tester, 'Sesso'), 'X');
    expect(_campo(tester, 'Gruppo sanguigno'), 'H');
    expect(_campo(tester, 'Fattore RH'), '?');
    for (final testo in [
      'CATEGORIA_NUOVA',
      'FONTE_NUOVA',
      'SMS',
      'SONDAGGI',
      'FORSE, 03/02/2026, modulo',
      'AVVISO_NUOVO',
    ]) {
      expect(find.text(testo), findsOneWidget, reason: testo);
    }
  });

  testWidgets('anonimizzata: lo dice e della nascita mostra solo l\'anno', (
    tester,
  ) async {
    const quando = '2026-11-02T10:00:00+01:00';
    await _apri(tester, [
      _con({'anonimizzato_il': quando, 'data_nascita': '1958-01-01'}),
    ]);

    expect(
      find.text(
        'Scheda anonimizzata il ${testoData(DateTime.parse(quando).toLocal())}: '
        'si può solo leggere.',
      ),
      findsOneWidget,
    );
    expect(_campo(tester, 'Anno di nascita'), '1958');
    expect(find.text('Data di nascita'), findsNothing);
    expect(find.textContaining('01/01/1958'), findsNothing);
  });

  group('errori', () {
    final altro = idDonatore(7);
    Risponde unita({Object? dettagli}) => Risponde.errore(
      404,
      'SCHEDA_UNITA',
      messaggio: 'La scheda è stata unita in quella con matricola 7.',
      dettagli: dettagli,
    );
    final dettagli = [
      {'id': altro, 'matricola': 7},
    ];

    testWidgets('scheda unita: «Apri la scheda» porta a quella che resta', (
      tester,
    ) async {
      final (c, server) = await _apri(
        tester,
        [unita(dettagli: dettagli)],
        altri: {
          'GET /donatori/$altro': [
            _ok(schedaJson(matricola: 7, nome: 'Bruno')),
          ],
        },
      );
      expect(
        find.text('La scheda è stata unita in quella con matricola 7.'),
        findsOneWidget,
      );
      expect(_riprova, findsNothing);
      expect(_registro, findsNothing);

      await _tocca(tester, _apriLaScheda);

      expect(_percorso(c), percorsoScheda(altro));
      expect(find.text('Prova Bruno'), findsOneWidget);
      expect(find.byType(RiquadroMessaggio), findsNothing);
      expect(server.richiesteA('GET /donatori/$altro'), hasLength(1));
    });

    testWidgets('scheda unita senza dettagli leggibili: solo il messaggio', (
      tester,
    ) async {
      await _apri(tester, [unita()]);

      expect(find.byType(RiquadroMessaggio), findsOneWidget);
      expect(_apriLaScheda, findsNothing);
    });

    testWidgets('scheda che non esiste', (tester) async {
      await _apri(tester, [
        Risponde.errore(
          404,
          'DONATORE_NON_TROVATO',
          messaggio: 'Il donatore non esiste.',
        ),
      ]);

      expect(find.text('Il donatore non esiste.'), findsOneWidget);
      expect(find.text('Scheda del donatore'), findsOneWidget);
    });

    testWidgets('senza rete: «Riprova» rilegge', (tester) async {
      final (_, server) = await _apri(tester, [
        Fallisce.connessione(),
        _ok(schedaJson()),
      ]);
      expect(find.byType(RiquadroMessaggio), findsOneWidget);
      expect(find.text(_datiVecchi), findsNothing);

      await _tocca(tester, _riprova);

      expect(find.text('Prova Anna'), findsOneWidget);
      expect(find.byType(RiquadroMessaggio), findsNothing);
      expect(server.richiesteA(_lettura), hasLength(2));
    });

    testWidgets('«Aggiorna» che fallisce tiene i dati e lo dice', (
      tester,
    ) async {
      final (_, server) = await _apri(tester, [
        _ok(schedaJson()),
        Fallisce.connessione(),
      ]);
      expect(server.richiesteA(_lettura), hasLength(1));

      await _tocca(tester, _aggiorna);

      expect(server.richiesteA(_lettura), hasLength(2));
      expect(find.byType(RiquadroMessaggio), findsOneWidget);
      expect(find.text('Prova Anna'), findsOneWidget);
      expect(find.text(_datiVecchi), findsOneWidget);
    });

    testWidgets('«Aggiorna» su una scheda unita nel frattempo toglie i dati', (
      tester,
    ) async {
      await _apri(tester, [
        _con({'telefono': '000 111'}),
        unita(dettagli: dettagli),
      ]);

      await _tocca(tester, _aggiorna);

      expect(find.text('Prova Anna'), findsNothing);
      expect(find.text('000 111'), findsNothing);
      expect(_apriLaScheda, findsOneWidget);
    });

    testWidgets(
      'la risposta di un altro donatore, arrivata tardi, non si vede',
      (tester) async {
        final tardi = Completer<Esito>();
        final (c, _) = await _apri(
          tester,
          [Attende(tardi.future)],
          altri: {
            'GET /donatori/$altro': [
              _ok(schedaJson(matricola: 7, nome: 'Bruno')),
            ],
          },
        );

        c.read(routerProvider).go(percorsoScheda(altro));
        await lascia(tester);
        tardi.complete(_ok(schedaJson()));
        await lascia(tester);

        expect(find.text('Prova Bruno'), findsOneWidget);
        expect(find.text('Prova Anna'), findsNothing);
      },
    );
  });

  testWidgets('«Indietro» torna a Donatori', (tester) async {
    final (c, _) = await _apri(tester, [_ok(schedaJson())]);

    await _tocca(tester, find.widgetWithText(OutlinedButton, 'Indietro'));

    expect(_percorso(c), percorsoDonatori);
  });

  testWidgets('riaprendo la scheda si rilegge: i dati non restano', (
    tester,
  ) async {
    final (c, server) = await _apri(tester, [
      _ok(schedaJson()),
      _con({'telefono': '000 999'}),
    ]);

    c.read(routerProvider).go(percorsoDonatori);
    await lascia(tester);
    c.read(routerProvider).go(percorsoScheda(_id));
    await lascia(tester);

    expect(server.richiesteA(_lettura), hasLength(2));
    expect(find.text('000 999'), findsOneWidget);
  });

  group('«Modifiche nel registro»', () {
    for (final ruolo in ['LIVELLO_1', 'AMMINISTRATORE_SISTEMA']) {
      testWidgets('$ruolo va al registro della riga del donatore', (
        tester,
      ) async {
        final (c, _) = await _apri(tester, [_ok(schedaJson())], ruolo: ruolo);

        await _tocca(tester, _registro);

        expect(
          _percorso(c),
          percorsoRegistroRiga(tabella: 'donatore', idRiga: _id),
        );
      });
    }

    testWidgets('LIVELLO_2 non lo vede', (tester) async {
      await _apri(tester, [_ok(schedaJson())], ruolo: 'LIVELLO_2');

      expect(_registro, findsNothing);
      expect(find.text('Prova Anna'), findsOneWidget);
    });
  });

  group('a 150 % in 1280×720 ci sta tutto', () {
    for (final ruolo in ['LIVELLO_2', 'AMMINISTRATORE_SISTEMA']) {
      testWidgets(ruolo, (tester) async {
        final lungo = 'testo lungo di prova ' * 20;
        await _apri(
          tester,
          [
            _ok({
              ...schedaJson(
                cognome: 'Cognomemoltolungodiprova Della Rovere',
                nome: 'Annamaria Francesca',
              ),
              'email': '${'indirizzomoltolungo' * 4}@example.com',
              'note': lungo,
              'da_rivedere': 'x' * 30,
              'segno_65_anni': true,
              'telefono_da_verificare': true,
              'stato_mostrato': 'SOSPESO',
              'idoneo_oggi': false,
              'ferma_oggi': ['PERIODO', 'INTERVALLO', 'LIMITE_ANNUO'],
              'periodi': [periodoJson(motivo: lungo, note: lungo)],
              'donazioni': [
                for (var i = 0; i < 80; i++)
                  donazioneJson(tipo: 'Plasma e piastrine', note: lungo),
              ],
              'consensi': [
                consensoJson(modo: 'ACCETTAZIONE'),
                consensoJson(canale: 'EMAIL', modo: 'TELEFONATA'),
              ],
              'segnalazioni': [
                segnalazioneJson(tipo: 'PREMIO_SOTTO_SOGLIA', nota: lungo),
              ],
            }),
          ],
          ruolo: ruolo,
          scala: 150,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Matricola 12'), findsOneWidget);
      });
    }
  });
}

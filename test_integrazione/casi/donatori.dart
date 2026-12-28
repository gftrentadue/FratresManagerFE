/// La ricerca dei donatori (FE-2, P3) contro il Server vero. I donatori li
/// crea questo file, tutti sintetici: `prepara` non ne ha.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/data_api.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';

import '../ambiente.dart';

/// Un codice fiscale inventato con il carattere di controllo giusto, che il
/// Server verifica. Il client non lo calcola (DFE-83): serve solo alle prove.
String codiceFiscaleSintetico(int numero) {
  // Valori nelle posizioni dispari; le cifre valgono come le lettere A … J.
  const dispari = [
    1, 0, 5, 7, 9, 13, 15, 17, 19, 21, 2, 4, 18, //
    20, 11, 3, 6, 8, 12, 14, 16, 10, 22, 25, 24, 23,
  ];
  final primi = 'ZZZAAA80A01Z${numero.toString().padLeft(3, '0')}';
  var somma = 0;
  for (var i = 0; i < primi.length; i++) {
    final carattere = primi.codeUnitAt(i);
    final valore = carattere >= 65 ? carattere - 65 : carattere - 48;
    somma += i.isEven ? dispari[valore] : valore;
  }
  return '$primi${String.fromCharCode(65 + somma % 26)}';
}

void proveDonatori() {
  group('ricerca dei donatori', () {
    late PcDiProva admin;
    late int accentato;
    late int senzaNascita;

    final annoDi67 = DateTime.now().year - 67;

    Future<int> crea(Map<String, Object?> campi) async {
      final risposta = await admin.contenitore
          .read(servizioScritturaProvider)
          .esegui(
            'POST',
            '/donatori',
            operazione: admin.operazione(),
            corpo: campi,
          );
      return risposta.dati['matricola']! as int;
    }

    setUpAll(() async {
      admin = PcDiProva('PC-DONATORI');
      await admin.entra(nomeAmministratore);
      accentato = await crea({
        'cognome': "D'Àlbero",
        'nome': 'Giulia',
        'codice_fiscale': codiceFiscaleSintetico(1),
        'data_nascita': '$annoDi67-01-01',
        'telefono': '000 555 1234',
      });
      senzaNascita = await crea({
        'cognome': 'Collaudo',
        'nome': 'Piero',
        'codice_fiscale': codiceFiscaleSintetico(2),
      });
    });
    tearDownAll(() => admin.chiudi());

    Future<List<int>> matricole(String testo) async => [
      for (final riga in (await admin.donatori.cerca(testo)).risultati)
        riga.matricola,
    ];

    test('per cognome e nome, senza badare ad accenti e apostrofi', () async {
      expect(await matricole('dalbero g'), [accentato]);
      expect(await matricole('giulia dal'), [accentato]);
      expect(await matricole("D'Al"), [accentato]);
    });

    test('per matricola, per telefono e per codice fiscale', () async {
      expect((await matricole('$senzaNascita')).first, senzaNascita);
      expect(await matricole('5551234'), [accentato]);
      expect(await matricole(codiceFiscaleSintetico(1)), [accentato]);
    });

    test('la riga si legge: data, stato e segni', () async {
      final trovata = (await admin.donatori.cerca('dalbero')).risultati.single;
      expect(trovata.cognome, "D'Àlbero");
      expect(trovata.dataNascita, Giorno.esistente(annoDi67, 1, 1));
      expect(trovata.telefono, '000 555 1234');
      expect(trovata.stato, 'ATTIVO');
      expect(trovata.segno65Anni, isTrue);
      expect(trovata.dataNascitaMancante, isFalse);
      expect(trovata.matricolaUnita, isNull);

      final senza = (await admin.donatori.cerca('collaudo p')).risultati.single;
      expect(senza.dataNascita, isNull);
      expect(senza.dataNascitaMancante, isTrue);
      expect(senza.telefono, isNull);
    });

    test('nessun risultato e ricerca troppo corta', () async {
      final niente = await admin.donatori.cerca('nessunocosi');
      expect(niente.risultati, isEmpty);
      expect(niente.altri, isFalse);

      await erroreDi(admin.donatori.cerca('d'), 'RICERCA_TROPPO_CORTA');
    });

    test('LIVELLO_3 non cerca', () async {
      final terzo = await creaUtenza(admin, ruolo: Ruolo.livello3);
      final pc = PcDiProva('PC-DONATORI-L3');
      addTearDown(pc.chiudi);
      await attiva(admin, pc, terzo);

      await erroreDi(pc.donatori.cerca('dalbero'), 'PERMESSO_NEGATO');
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/sessione.dart';

import '../../sessione_prova.dart';

void main() {
  test('legge la risposta del login', () {
    final sessione = Sessione.daJson(
      rispostaAccesso(token: 'abc', ruolo: 'AMMINISTRATORE_SISTEMA'),
    );

    expect(sessione.token, 'abc');
    expect(sessione.nomeCompleto, 'Mario Rossi');
    expect(sessione.nomeUtente, 'mario.rossi');
    expect(sessione.ruolo, Ruolo.amministratoreSistema);
    expect(sessione.scalaTesto, 100);
  });

  test('conosce i quattro ruoli del contratto', () {
    expect([
      for (final codice in [
        'LIVELLO_1',
        'LIVELLO_2',
        'LIVELLO_3',
        'AMMINISTRATORE_SISTEMA',
      ])
        Ruolo.daCodice(codice),
    ], Ruolo.values);
    expect(Ruolo.daCodice('livello_1'), isNull);
  });

  test('un ruolo sconosciuto non è una sessione', () {
    expect(
      () => Sessione.daJson(rispostaAccesso(ruolo: 'SUPERUTENTE')),
      throwsFormatException,
    );
  });

  test('una risposta senza token o utente non è una sessione', () {
    expect(() => Sessione.daJson(<String, Object?>{}), throwsA(anything));
    expect(() => Sessione.daJson(null), throwsA(anything));
    expect(
      () => Sessione.daJson({...rispostaAccesso(), 'token': 5}),
      throwsA(isA<TypeError>()),
    );
  });

  test('una scala fuori dai livelli vale 100 e non rifiuta l\'accesso', () {
    for (final scala in [70, 200, 'grande', null]) {
      expect(
        Sessione.daJson(rispostaAccesso(scalaTesto: scala)).scalaTesto,
        100,
      );
    }
    expect(Sessione.daJson(rispostaAccesso(scalaTesto: 130)).scalaTesto, 130);
  });

  test('non tiene la credenziale per il lavoro senza rete', () {
    final json = rispostaAccesso()
      ..['credenziale_offline'] = {'verificatore': 'riservato'};

    expect(Sessione.daJson(json).toString(), isNot(contains('riservato')));
  });

  test('toString non mostra il token', () {
    expect(
      sessioneProva(token: 'segretissimo').toString(),
      isNot(contains('segretissimo')),
    );
  });
}

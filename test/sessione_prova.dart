import 'package:fratres_manager/core/api/sessione.dart';

/// Una sessione sintetica per le prove: nessun dato di persone vere.
Sessione sessioneProva({
  String token = 'token-di-prova',
  Ruolo ruolo = Ruolo.livello1,
  int scalaTesto = 100,
}) => Sessione(
  token: token,
  id: '8b1e6a52-0c3d-4f7a-9e21-5d4c3b2a1f00',
  nome: 'Mario',
  cognome: 'Rossi',
  nomeUtente: 'mario.rossi',
  ruolo: ruolo,
  scalaTesto: scalaTesto,
);

/// La risposta di `POST /accesso` e `POST /accesso/primo` con la sessione data.
Map<String, Object?> rispostaAccesso({
  String token = 'token-di-prova',
  String ruolo = 'LIVELLO_1',
  Object? scalaTesto = 100,
  String nome = 'Mario',
  String cognome = 'Rossi',
}) => {
  'token': token,
  'utente': {
    'id': '8b1e6a52-0c3d-4f7a-9e21-5d4c3b2a1f00',
    'nome': nome,
    'cognome': cognome,
    'nome_utente': 'mario.rossi',
    'ruolo': ruolo,
    'scala_testo': scalaTesto,
  },
  'pc_di_sede': false,
  'credenziale_offline': null,
};

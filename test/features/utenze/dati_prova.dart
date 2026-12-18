import 'package:fratres_manager/features/utenze/dominio/utenza.dart';

/// Un'utenza come la scrive `GET /utenti`, con dati sintetici.
Map<String, Object?> utenzaJson({
  String id = '11111111-0000-4000-8000-000000000001',
  String nome = 'Giulia',
  String cognome = 'Bianchi',
  String nomeUtente = 'giulia.bianchi',
  String ruolo = 'LIVELLO_2',
  bool attivo = true,
  bool devImpostare = false,
  String? bloccatoFinoA,
  int versione = 3,
}) => {
  'id': id,
  'nome': nome,
  'cognome': cognome,
  'nome_utente': nomeUtente,
  'ruolo': ruolo,
  'attivo': attivo,
  'deve_impostare_password': devImpostare,
  'bloccato_fino_a': bloccatoFinoA,
  'versione': versione,
};

/// Lo stesso, già letto come [Utenza].
Utenza utenzaProva({
  String id = '11111111-0000-4000-8000-000000000001',
  String ruolo = 'LIVELLO_2',
  bool attivo = true,
  bool devImpostare = false,
  String? bloccatoFinoA,
  int versione = 3,
}) => Utenza.daJson(
  utenzaJson(
    id: id,
    ruolo: ruolo,
    attivo: attivo,
    devImpostare: devImpostare,
    bloccatoFinoA: bloccatoFinoA,
    versione: versione,
  ),
);

/// La risposta di una scrittura: `{id, versione}`.
Map<String, Object?> rispostaScritturaProva({
  String id = '11111111-0000-4000-8000-000000000001',
  int versione = 4,
  Map<String, Object?>? avviso,
  Map<String, Object?> altro = const {},
}) => {'id': id, 'versione': versione, 'avviso': ?avviso, ...altro};

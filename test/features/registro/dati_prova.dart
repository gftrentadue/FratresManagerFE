// Voci di registro sintetiche, nella forma del contratto.

const idAutoreProva = '11111111-0000-4000-8000-000000000001';
const idRigaProva = '33333333-0000-4000-8000-000000000001';

Map<String, Object?> autoreJson({
  String id = idAutoreProva,
  String nome = 'Anna',
  String cognome = 'Verdi',
}) => {
  'id': id,
  'nome': nome,
  'cognome': cognome,
  'nome_utente': '${nome.toLowerCase()}.${cognome.toLowerCase()}',
};

Map<String, Object?> voceJson({
  int id = 100,
  String? tabella = 'utente',
  String? idRiga = idRigaProva,
  String operazione = 'MODIFICA',
  Map<String, Object?>? prima = const {'nome': 'Mario'},
  Map<String, Object?>? dopo = const {'nome': 'Maria'},
  String dataOra = '2026-12-20T10:15:30+01:00',
  bool conAutore = true,
  String? pc = 'PC-SEGRETERIA',
}) => {
  'id': id,
  'tabella': tabella,
  'id_riga': idRiga,
  'operazione': operazione,
  'valori_prima': prima,
  'valori_dopo': dopo,
  'versione': 3,
  'ora_modifica': dataOra,
  'utente_id': conAutore ? idAutoreProva : null,
  'dispositivo_id': null,
  'data_ora': dataOra,
  'autore': conAutore ? autoreJson() : null,
  'nome_dispositivo': pc,
};

/// Una pagina di [quante] voci dalla più recente, con id da [dal] in giù.
List<Map<String, Object?>> paginaJson({int dal = 1000, int quante = 50}) => [
  for (var i = 0; i < quante; i++)
    voceJson(id: dal - i, operazione: 'OP-${dal - i}'),
];

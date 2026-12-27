import 'package:fratres_manager/features/dispositivi/dominio/pc.dart';

/// Un PC come lo scrive `GET /dispositivi`, con dati sintetici.
Map<String, Object?> pcJson({
  String id = '22222222-0000-4000-8000-000000000001',
  String nome = 'PC-SALA',
  bool sede = false,
  Map<String, Object?>? registratoDa = const {
    'id': '8b1e6a52-0c3d-4f7a-9e21-5d4c3b2a1f00',
    'nome': 'Mario',
    'cognome': 'Rossi',
    'nome_utente': 'mario.rossi',
  },
  String registratoIl = '2026-12-01T09:30:00+01:00',
  String? ultimoUso = '2026-12-20T18:05:00+01:00',
  String? revocatoIl,
  int versione = 3,
}) => {
  'id': id,
  'nome': nome,
  'sede': sede,
  'registrato_da': registratoDa,
  'registrato_il': registratoIl,
  'ultimo_uso_il': ultimoUso,
  'revocato_il': revocatoIl,
  'versione': versione,
};

/// Lo stesso, già letto come [Pc].
Pc pcProva({bool sede = false, String? revocatoIl}) =>
    Pc.daJson(pcJson(sede: sede, revocatoIl: revocatoIl));

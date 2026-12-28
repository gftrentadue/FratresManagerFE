/// L'ambiente delle prove di integrazione (DFE-18): PC con il client vero,
/// senza interfaccia, contro l'API di prova. Solo dati sintetici.
library;

import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/api/client_api.dart';
import 'package:fratres_manager/core/api/errore_api.dart';
import 'package:fratres_manager/core/api/operazione.dart';
import 'package:fratres_manager/core/api/provider_api.dart';
import 'package:fratres_manager/core/api/sessione.dart';
import 'package:fratres_manager/core/configurazione/configurazione.dart';
import 'package:fratres_manager/core/configurazione/postazione.dart';
import 'package:fratres_manager/core/scala/servizio_scala.dart';
import 'package:fratres_manager/features/accesso/dati/servizio_accesso.dart';
import 'package:fratres_manager/features/anagrafica/dati/repository_donatori.dart';
import 'package:fratres_manager/features/anagrafica/dati/repository_elenchi.dart';
import 'package:fratres_manager/features/dispositivi/dati/repository_dispositivi.dart';
import 'package:fratres_manager/features/registro/dati/repository_registro.dart';
import 'package:fratres_manager/features/utenze/dati/repository_utenze.dart';
import 'package:fratres_manager/features/utenze/dominio/utenza.dart';
import 'package:uuid/uuid.dart';

/// La password che le prove danno a ogni utenza che creano.
const passwordDiProva = 'Password-di-prova1';

final _indirizzo = Uri.parse('http://127.0.0.1:8001/api/v1');

String _variabile(String nome) {
  final valore = Platform.environment[nome];
  if (valore == null || valore.isEmpty) {
    throw StateError(
      'Manca $nome: le prove si lanciano con scripts\\integrazione.ps1.',
    );
  }
  return valore;
}

/// L'amministratore creato da `prepara`.
String get nomeAmministratore => _variabile('FRATRES_PROVA_NOME_UTENTE');
String get codiceAmministratore => _variabile('FRATRES_PROVA_CODICE');

/// Sei caratteri diversi a ogni giro, per nomi che non si ripetono.
String sigla() => const Uuid().v4().substring(0, 6);

/// Un PC con il gestionale: il suo identificativo, la sua sessione, i servizi e
/// i repository dell'app.
class PcDiProva {
  PcDiProva(this.nome) : id = const Uuid().v4() {
    contenitore = ProviderContainer(
      retry: nessunRitento,
      overrides: [
        configurazioneProvider.overrideWithValue(
          Configurazione(indirizzoApi: _indirizzo),
        ),
        postazioneProvider.overrideWithValue(
          Postazione(idDispositivo: id, nomeComputer: nome),
        ),
      ],
    );
    // Come nell'app, dove la scala è sempre in ascolto della sessione.
    contenitore.listen(scalaTestoProvider, (_, _) {});
  }

  /// Il `nome_dispositivo` mandato al login.
  final String nome;

  /// L'`X-Dispositivo`.
  final String id;

  late final ProviderContainer contenitore;

  ClientApi get client => contenitore.read(clientApiProvider);
  ServizioAccesso get accesso =>
      contenitore.read(servizioAccessoProvider.notifier);
  ErroreApi? get erroreAccesso =>
      contenitore.read(servizioAccessoProvider).errore;

  /// Il codice con cui il Server ha rifiutato l'ultimo accesso.
  String? get codiceErroreAccesso => switch (erroreAccesso) {
    ErroreServer(:final codice) => codice,
    _ => null,
  };
  Sessione? get sessione => contenitore.read(sessioneProvider);
  String? get motivoFineSessione =>
      contenitore.read(motivoFineSessioneProvider);
  RepositoryUtenze get utenze => contenitore.read(repositoryUtenzeProvider);
  RepositoryDispositivi get dispositivi =>
      contenitore.read(repositoryDispositiviProvider);
  RepositoryRegistro get registro =>
      contenitore.read(repositoryRegistroProvider);
  RepositoryElenchi get elenchi => contenitore.read(repositoryElenchiProvider);
  RepositoryDonatori get donatori =>
      contenitore.read(repositoryDonatoriProvider);

  /// Un'operazione nuova, come al clic dell'operatore.
  Operazione operazione() =>
      contenitore.read(servizioScritturaProvider).nuovaOperazione();

  Future<Sessione> entra(String nomeUtente) async {
    await accesso.accedi(nomeUtente: nomeUtente, password: passwordDiProva);
    expect(erroreAccesso, isNull);
    return sessione!;
  }

  /// Il codice nel campo password, poi la scelta della password (DFE-40).
  Future<Sessione> primoAccesso(String nomeUtente, String codice) async {
    await accesso.accedi(nomeUtente: nomeUtente, password: codice);
    expect(
      contenitore.read(primoAccessoProvider),
      isNotNull,
      reason: '$erroreAccesso',
    );
    await accesso.primoAccesso(
      password: passwordDiProva,
      confermaPassword: passwordDiProva,
    );
    expect(erroreAccesso, isNull);
    return sessione!;
  }

  void chiudi() => contenitore.dispose();
}

/// L'utenza [id] come la vede [pc].
Future<Utenza> leggiUtenza(PcDiProva pc, String id) async =>
    (await pc.utenze.elenca()).singleWhere((u) => u.id == id);

/// Crea un'utenza sintetica e ne restituisce id e nome utente.
Future<({String id, String nomeUtente})> creaUtenza(
  PcDiProva admin, {
  Ruolo ruolo = Ruolo.livello2,
}) async {
  final risposta = await admin.utenze.crea(
    admin.operazione(),
    nome: 'Prova',
    cognome: 'Sintetica${sigla()}',
    ruolo: ruolo,
  );
  // La risposta non ha il nome utente: si legge dall'elenco, come fa l'app.
  final creata = await leggiUtenza(admin, risposta.id);
  return (id: risposta.id, nomeUtente: creata.nomeUtente);
}

/// Il codice di primo accesso dell'utenza [utenza] e il primo accesso da [pc].
Future<void> attiva(
  PcDiProva admin,
  PcDiProva pc,
  ({String id, String nomeUtente}) utenza,
) async {
  final codice = await admin.utenze.generaCodice(utenza.id);
  await pc.primoAccesso(utenza.nomeUtente, codice.valore);
}

/// La richiesta deve fallire con [codice] del Server.
Future<ErroreServer> erroreDi(Future<Object?> richiesta, String codice) async {
  try {
    await richiesta;
  } on ErroreServer catch (errore) {
    expect(errore.codice, codice);
    return errore;
  }
  fail('Il Server doveva rispondere $codice.');
}

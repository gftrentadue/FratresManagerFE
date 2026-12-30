import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/api/provider_api.dart';
import 'core/api/sessione.dart';
import 'core/connessione/copertura_connessione.dart';
import 'core/connessione/servizio_connessione.dart';
import 'core/connessione/stato_connessione.dart';
import 'core/navigazione/conferma_chiusura.dart';
import 'core/navigazione/guscio_app.dart';
import 'core/navigazione/modulo_aperto.dart';
import 'core/navigazione/pagine.dart';
import 'core/navigazione/voci_menu.dart';
import 'core/scala/scorciatoie_scala.dart';
import 'core/scala/selettore_scala.dart';
import 'core/scala/servizio_scala.dart';
import 'core/tema/tema.dart';
import 'features/accesso/dati/servizio_accesso.dart';
import 'features/accesso/dominio/primo_accesso_in_corso.dart';
import 'features/accesso/interfaccia/schermata_login.dart';
import 'features/accesso/interfaccia/schermata_primo_accesso.dart';
import 'features/anagrafica/interfaccia/conserva_ricerca.dart';
import 'features/anagrafica/interfaccia/pagina_donatori.dart';
import 'features/anagrafica/interfaccia/pagina_nuovo_donatore.dart';
import 'features/anagrafica/interfaccia/pagina_scheda.dart';
import 'features/dispositivi/interfaccia/pagina_dispositivi.dart';
import 'features/registro/dominio/filtri_registro.dart';
import 'features/registro/interfaccia/pagina_registro.dart';
import 'features/utenze/interfaccia/pagina_utenze.dart';

const percorsoAccesso = '/accesso';
const percorsoPrimoAccesso = '/accesso/primo';

/// Quanto si aspetta, al massimo, ciò che va fatto prima di chiudere (DFE-96).
const limitePrimaDiChiudere = Duration(seconds: 1);

/// Dove mandare chi chiede [dove] (DFE-38, DFE-51), o `null` se può restare.
///
/// Senza sessione ([ruolo] `null`) si vede solo l'accesso (e, dopo il 409, la
/// scelta della password). Con la sessione, solo le pagine del ruolo: ogni
/// altro percorso, anche sconosciuto, porta **direttamente** alla prima voce
/// del ruolo, senza passare da altre pagine.
String? destinazione({
  required String dove,
  required Ruolo? ruolo,
  required bool primoAccessoInCorso,
}) {
  if (ruolo != null) {
    return percorsoPermesso(ruolo, dove) ? null : percorsoIniziale(ruolo);
  }
  final voluta = primoAccessoInCorso ? percorsoPrimoAccesso : percorsoAccesso;
  return dove == voluta ? null : voluta;
}

/// Il router si crea una sola volta; la sessione e il primo accesso in corso
/// lo fanno rivalutare con `refreshListenable` (DFE-38).
final routerProvider = Provider<GoRouter>((ref) {
  final cambiato = ValueNotifier<int>(0);
  ref.listen<Sessione?>(sessioneProvider, (_, _) => cambiato.value++);
  ref.listen<PrimoAccessoInCorso?>(
    primoAccessoProvider,
    (_, _) => cambiato.value++,
  );
  final router = GoRouter(
    initialLocation: percorsoNessunaFunzione,
    refreshListenable: cambiato,
    redirect: (context, stato) => destinazione(
      dove: stato.uri.path,
      ruolo: ref.read(sessioneProvider)?.ruolo,
      primoAccessoInCorso: ref.read(primoAccessoProvider) != null,
    ),
    routes: [
      GoRoute(
        path: percorsoAccesso,
        builder: (context, stato) => const SchermataLogin(),
      ),
      GoRoute(
        path: percorsoPrimoAccesso,
        builder: (context, stato) => const SchermataPrimoAccesso(),
      ),
      ShellRoute(
        builder: (context, stato, child) => ConservaRicerca(
          child: GuscioApp(percorso: stato.uri.path, child: child),
        ),
        routes: [
          GoRoute(
            path: percorsoNessunaFunzione,
            builder: (context, stato) => const PaginaNessunaFunzione(),
          ),
          GoRoute(
            path: percorsoDonatori,
            builder: (context, stato) => const PaginaDonatori(),
            // Sottopagine: la ricerca resta sotto, per tornarci. «nuovo» va
            // prima di «:id», o sarebbe letto come un identificativo.
            routes: [
              GoRoute(
                path: 'nuovo',
                builder: (context, stato) => const PaginaNuovoDonatore(),
                // Menu, «Indietro» e «Apri la scheda»: con dati scritti si
                // chiede (DFE-81). A sessione finita si va e basta.
                onExit: (context, stato) {
                  if (ref.read(sessioneProvider) == null) return true;
                  final procedi = confermaAbbandono(
                    modulo: ref.read(moduloApertoProvider),
                    contesto: context,
                    uscita: Uscita.pagina,
                  );
                  if (procedi is bool) return procedi;
                  // La sessione può finire con la domanda aperta.
                  return procedi.then(
                    (si) => si && ref.read(sessioneProvider) != null,
                  );
                },
              ),
              GoRoute(
                path: ':id',
                builder: (context, stato) {
                  final id = stato.pathParameters['id']!;
                  // Solo dopo un inserimento: la matricola appena assegnata.
                  final extra = stato.extra;
                  // La chiave fa ripartire la pagina con un altro donatore
                  // («Apri la scheda» di una scheda unita).
                  return PaginaScheda(
                    key: ValueKey(id),
                    id: id,
                    matricolaAssegnata: extra is int ? extra : null,
                  );
                },
              ),
            ],
          ),
          GoRoute(
            path: percorsoUtenze,
            builder: (context, stato) => const PaginaUtenze(),
          ),
          GoRoute(
            path: percorsoRegistro,
            // La chiave fa ripartire la pagina quando cambia la riga chiesta.
            builder: (context, stato) => PaginaRegistro(
              key: ValueKey(stato.uri.query),
              iniziali: FiltriRegistro.daIndirizzo(stato.uri.queryParameters),
            ),
          ),
          GoRoute(
            path: percorsoDispositivi,
            builder: (context, stato) => const PaginaDispositivi(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    cambiato.dispose();
  });
  return router;
});

/// L'app: router, tema, lingua, scala del testo, guscio del collegamento (P6),
/// scorciatoie della scala (DFE-48) e uscita alla chiusura della finestra
/// (DFE-42).
class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _StatoApp();
}

class _StatoApp extends ConsumerState<App> {
  late final AppLifecycleListener _ascoltoChiusura;

  /// L'operatore ha già detto di chiudere: mentre l'uscita è in corso non si
  /// chiede di nuovo.
  bool _chiusuraConfermata = false;

  /// Ciò che si sta facendo prima di chiudere: una seconda «X» aspetta questo.
  Future<void>? _primaDiChiudere;

  @override
  void initState() {
    super.initState();
    _ascoltoChiusura = AppLifecycleListener(onExitRequested: _chiusura);
    // Un gestore globale e non dei widget: funziona anche senza focus, per
    // esempio sotto la copertura «Non collegato» (DFE-48).
    HardwareKeyboard.instance.addHandler(_tasto);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_tasto);
    _ascoltoChiusura.dispose();
    super.dispose();
  }

  /// Ctrl +, Ctrl −, Ctrl 0 (DFE-48). Conta solo la pressione, non la
  /// ripetizione; la combinazione si consuma.
  bool _tasto(KeyEvent evento) {
    if (evento is KeyUpEvent) return false;
    final tastiera = HardwareKeyboard.instance;
    final azione = azioneScorciatoia(
      evento.logicalKey,
      control: tastiera.isControlPressed,
      alt: tastiera.isAltPressed,
      meta: tastiera.isMetaPressed,
    );
    if (azione == null) return false;
    if (evento is KeyDownEvent) {
      final scala = ref.read(servizioScalaProvider.notifier);
      switch (azione) {
        case AzioneScala.ingrandisci:
          scala.passo(1);
        case AzioneScala.riduci:
          scala.passo(-1);
        case AzioneScala.ripristina:
          scala.ripristina();
      }
    }
    return true;
  }

  /// Va avviato prima dell'uscita, che può togliere la finestra che ha
  /// qualcosa da fare, e aspettato prima di rispondere (DFE-96). Sta dentro il
  /// tempo dell'uscita, perché parte insieme a lei.
  Future<void> _avviaPrimaDiChiudere() => _primaDiChiudere ??= ref
      .read(moduloApertoProvider)
      .primaDiChiudere()
      .timeout(limitePrimaDiChiudere, onTimeout: () {});

  /// La «X» e Alt+F4: si chiede conferma (DFE-93), poi prima di chiudere si
  /// svuotano gli appunti (DFE-96) e si prova l'uscita, al massimo
  /// [limiteUscita] (DFE-42).
  Future<AppExitResponse> _chiusura() async {
    // Senza collegamento si chiude subito, anche con la domanda già aperta:
    // starebbe sotto la copertura, senza modo di rispondere (DFE-69, DFE-95).
    if (ref.read(connessioneProvider).coperto) {
      final prima = _avviaPrimaDiChiudere();
      // Aspetta solo un'uscita già partita.
      await ref
          .read(servizioAccessoProvider.notifier)
          .uscitaPerChiusura(collegato: false);
      await prima;
      return AppExitResponse.exit;
    }
    if (!_chiusuraConfermata) {
      // Con una scrittura in volo la domanda è quella (DFE-42). Con una già a
      // schermo la risposta è di no: un secondo clic non ne apre un'altra.
      final scritture = ref.read(scrittureInCorsoProvider);
      final modulo = ref.read(moduloApertoProvider);
      final contesto = ref
          .read(routerProvider)
          .routerDelegate
          .navigatorKey
          .currentState
          ?.overlay
          ?.context;
      final procedi = scritture.ciSono
          ? await confermaSeScritturaInCorso(
              scritture: scritture,
              modulo: modulo,
              contesto: contesto,
              uscita: false,
            )
          : await confermaAbbandono(
              modulo: modulo,
              contesto: contesto,
              uscita: Uscita.app,
            );
      if (!procedi) return AppExitResponse.cancel;
      _chiusuraConfermata = true;
    }
    final prima = _avviaPrimaDiChiudere();
    await ref
        .read(servizioAccessoProvider.notifier)
        .uscitaPerChiusura(
          collegato: ref.read(connessioneProvider) == const Collegato(),
        );
    await prima;
    return AppExitResponse.exit;
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Fratres Manager',
    theme: temaApp(),
    themeMode: ThemeMode.light,
    locale: const Locale('it'),
    supportedLocales: const [Locale('it')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: ref.watch(routerProvider),
    builder: (context, child) {
      // La scala dell'app sostituisce quella di Windows (DFE-47). Il
      // `MediaQuery` c'è sempre, anche al 100 %: l'albero non cambia forma e
      // un modulo aperto conserva testo e posizione.
      final scala = ref.watch(scalaTestoProvider);
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scala / 100)),
        child: GuscioConnessione(
          barraFinale: const SelettoreScala(),
          child: child!,
        ),
      );
    },
  );
}

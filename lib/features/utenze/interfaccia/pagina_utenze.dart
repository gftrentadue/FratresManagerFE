import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/navigazione/voci_menu.dart';
import '../../../core/tema/colori.dart';
import '../dati/elenco_utenze.dart';
import '../dominio/azioni_utenza.dart';
import '../dominio/utenza.dart';
import 'esito_finestra.dart';
import 'finestra_codice.dart';
import 'finestra_conferma.dart';
import 'finestra_modulo.dart';
import 'finestra_utenza.dart';

/// Un messaggio sopra l'elenco, finché l'operatore non lo chiude.
class _Messaggio {
  const _Messaggio(this.testo, {this.errore = false});

  final String testo;
  final bool errore;
}

/// La pagina Utenze (DFE-54): elenco con ricerca, stato e finestre per le
/// azioni (DFE-55 … DFE-59).
class PaginaUtenze extends ConsumerStatefulWidget {
  const PaginaUtenze({super.key});

  @override
  ConsumerState<PaginaUtenze> createState() => _StatoPaginaUtenze();
}

class _StatoPaginaUtenze extends ConsumerState<PaginaUtenze> {
  final _ricerca = TextEditingController();
  bool _mostraDisattivate = true;
  final _messaggi = <_Messaggio>[];

  @override
  void dispose() {
    _ricerca.dispose();
    super.dispose();
  }

  void _aggiungi(String? testo, {bool errore = false}) {
    if (testo == null) return;
    setState(() => _messaggi.add(_Messaggio(testo, errore: errore)));
  }

  List<Utenza> _filtra(List<Utenza> utenze) {
    final cerca = _ricerca.text.trim().toLowerCase();
    return [
      for (final u in utenze)
        if ((_mostraDisattivate || u.attivo) &&
            (cerca.isEmpty ||
                '${u.nome} ${u.cognome}'.toLowerCase().contains(cerca) ||
                u.cognomeNome.toLowerCase().contains(cerca) ||
                u.nomeUtente.toLowerCase().contains(cerca)))
          u,
    ];
  }

  Future<void> _nuova() async {
    final esito = await showDialog<EsitoFinestra>(
      context: context,
      builder: (_) => const FinestraModulo(),
    );
    await _concludi(esito);
  }

  Future<void> _apri(Utenza utenza) async {
    final scelta = await showDialog<AzioneScelta>(
      context: context,
      builder: (_) => FinestraUtenza(utenza: utenza),
    );
    if (scelta == null || !mounted) return;
    switch (scelta) {
      case AzioneScelta.modifica:
        await _concludi(
          await showDialog<EsitoFinestra>(
            context: context,
            builder: (_) => FinestraModulo(utenza: utenza),
          ),
        );
      case AzioneScelta.disattiva:
        await _conferma(utenza, AzioneConferma.disattiva);
      case AzioneScelta.reimposta:
        await _conferma(utenza, AzioneConferma.reimposta);
      case AzioneScelta.riattiva:
        await _conferma(utenza, AzioneConferma.riattiva);
      case AzioneScelta.generaCodice:
        await _mostraCodice(utenza.id, utenza.nomeUtente);
      case AzioneScelta.registro:
        context.go(percorsoRegistroRiga(tabella: 'utente', idRiga: utenza.id));
    }
  }

  Future<void> _conferma(Utenza utenza, AzioneConferma azione) async {
    final esito = await showDialog<EsitoFinestra>(
      context: context,
      builder: (_) => FinestraConferma(utenza: utenza, azione: azione),
    );
    await _concludi(esito);
  }

  /// Dopo una finestra di scrittura: messaggi, rilettura dell'elenco (DFE-57)
  /// e, se serve, l'offerta del codice di primo accesso.
  Future<void> _concludi(EsitoFinestra? esito) async {
    if (esito == null || !mounted) return;
    final Future<void> lettura = ref
        .read(elencoUtenzeProvider.notifier)
        .leggi();
    // I messaggi di prima riguardano azioni di prima.
    setState(_messaggi.clear);
    _aggiungi(esito.errore, errore: true);
    _aggiungi(esito.avviso?.messaggio);
    _aggiungi(esito.informazione);
    final offerta = esito.offerta;
    if (offerta == null) _aggiungi(esito.conferma);
    await lettura;
    if (!mounted || offerta == null) return;

    // Dopo una creazione la risposta può non avere il nome utente: si cerca
    // nell'elenco riletto.
    var nomeUtente = offerta.nomeUtente;
    if (nomeUtente == null) {
      for (final u in ref.read(elencoUtenzeProvider).utenze ?? <Utenza>[]) {
        if (u.id == offerta.idUtenza) nomeUtente = u.nomeUtente;
      }
    }
    if (offerta.motivo == MotivoOfferta.creata) {
      _aggiungi(
        nomeUtente == null
            ? 'Utenza creata.'
            : 'Utenza creata: nome utente $nomeUtente',
      );
    } else {
      _aggiungi(esito.conferma);
    }
    // La rilettura può aver chiuso la sessione (401): niente finestre sopra il
    // login.
    if (!mounted || ref.read(sessioneProvider) == null) return;
    final genera = await showDialog<bool>(
      context: context,
      builder: (_) =>
          FinestraOffertaCodice(motivo: offerta.motivo, nomeUtente: nomeUtente),
    );
    if (genera == true && mounted) {
      await _mostraCodice(offerta.idUtenza, nomeUtente);
    }
  }

  Future<void> _mostraCodice(String id, String? nomeUtente) async {
    if (ref.read(sessioneProvider) == null) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FinestraCodice(idUtenza: id, nomeUtente: nomeUtente),
    );
    if (mounted) await ref.read(elencoUtenzeProvider.notifier).leggi();
  }

  @override
  Widget build(BuildContext context) {
    final stato = ref.watch(elencoUtenzeProvider);
    final sessione = ref.watch(sessioneProvider);
    final tema = Theme.of(context);
    final adesso = DateTime.now();
    final visibili = _filtra(stato.utenze ?? const []);

    final intestazione = Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Utenze', style: tema.textTheme.headlineSmall),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: sessione != null && puoCreareUtenze(sessione.ruolo)
                    ? _nuova
                    : null,
                icon: const Icon(Icons.add),
                label: const Text('Nuova utenza'),
              ),
              OutlinedButton.icon(
                onPressed: stato.inLettura
                    ? null
                    : ref.read(elencoUtenzeProvider.notifier).leggi,
                icon: const Icon(Icons.refresh),
                label: const Text('Aggiorna'),
              ),
              SizedBox(
                width: 320,
                child: TextField(
                  controller: _ricerca,
                  decoration: const InputDecoration(
                    labelText: 'Cerca',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              SizedBox(
                width: 320,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mostra le disattivate'),
                  value: _mostraDisattivate,
                  onChanged: (v) => setState(() => _mostraDisattivate = v),
                ),
              ),
            ],
          ),
          for (final messaggio in _messaggi) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: RiquadroMessaggio(
                    testo: messaggio.testo,
                    errore: messaggio.errore,
                  ),
                ),
                IconButton(
                  tooltip: 'Chiudi il messaggio',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _messaggi.remove(messaggio)),
                ),
              ],
            ),
          ],
          if (stato.errore case final errore?) ...[
            const SizedBox(height: 12),
            RiquadroMessaggio(testo: errore.messaggio),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                onPressed: stato.inLettura
                    ? null
                    : ref.read(elencoUtenzeProvider.notifier).leggi,
                child: const Text('Riprova'),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (stato.utenze == null && stato.errore == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (stato.utenze != null) ...[
            const _IntestazioneTabella(),
            const Divider(height: 1),
          ],
        ],
      ),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: intestazione),
        if (stato.utenze != null && visibili.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nessuna utenza da mostrare.'),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            sliver: SliverList.builder(
              itemCount: visibili.length,
              itemBuilder: (context, i) => _RigaUtenza(
                utenza: visibili[i],
                adesso: adesso,
                suaUtenza: visibili[i].id == sessione?.id,
                onTap: () => _apri(visibili[i]),
              ),
            ),
          ),
      ],
    );
  }
}

const _pesi = [3, 2, 2, 3];

class _IntestazioneTabella extends StatelessWidget {
  const _IntestazioneTabella();

  @override
  Widget build(BuildContext context) {
    final stile = Theme.of(context).textTheme.labelLarge;
    const titoli = ['Cognome e nome', 'Nome utente', 'Ruolo', 'Stato'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
      child: Row(
        children: [
          for (var i = 0; i < titoli.length; i++)
            Expanded(
              flex: _pesi[i],
              child: Text(titoli[i], style: stile),
            ),
        ],
      ),
    );
  }
}

/// Una riga dell'elenco: si apre con il clic o con Invio (è un `InkWell`
/// raggiungibile con Tab). Le disattivate sono in grigio, e lo dice anche lo
/// stato scritto.
class _RigaUtenza extends StatelessWidget {
  const _RigaUtenza({
    required this.utenza,
    required this.adesso,
    required this.suaUtenza,
    required this.onTap,
  });

  final Utenza utenza;
  final DateTime adesso;
  final bool suaUtenza;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final spenta = !utenza.attivo;
    final stile = tema.textTheme.bodyMedium?.copyWith(
      color: spenta ? coloreRigaSpenta : null,
    );
    final celle = [
      suaUtenza ? '${utenza.cognomeNome} (tu)' : utenza.cognomeNome,
      utenza.nomeUtente,
      utenza.ruolo.etichetta,
      utenza.descrizioneStato(adesso),
    ];
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < celle.length; i++)
                  Expanded(
                    flex: _pesi[i],
                    child: Text(celle[i], style: stile),
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

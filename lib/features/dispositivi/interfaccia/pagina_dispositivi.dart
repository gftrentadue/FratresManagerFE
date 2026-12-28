import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/navigazione/voci_menu.dart';
import '../../../core/tema/colori.dart';
import '../dati/elenco_dispositivi.dart';
import '../dominio/pc.dart';
import 'esito_pc.dart';
import 'finestra_conferma_pc.dart';
import 'finestra_nome_pc.dart';
import 'finestra_pc.dart';

/// Un messaggio sopra l'elenco, finché l'operatore non lo chiude.
class _Messaggio {
  const _Messaggio(this.testo, {this.errore = false});

  final String testo;
  final bool errore;
}

/// La pagina Dispositivi, solo per l'amministratore di sistema (DFE-61):
/// elenco dei PC e finestre per le azioni (DFE-62, DFE-63).
class PaginaDispositivi extends ConsumerStatefulWidget {
  const PaginaDispositivi({super.key});

  @override
  ConsumerState<PaginaDispositivi> createState() => _StatoPaginaDispositivi();
}

class _StatoPaginaDispositivi extends ConsumerState<PaginaDispositivi> {
  final _messaggi = <_Messaggio>[];

  void _aggiungi(String? testo, {bool errore = false}) {
    if (testo == null) return;
    setState(() => _messaggi.add(_Messaggio(testo, errore: errore)));
  }

  Future<void> _apri(Pc pc) async {
    final scelta = await showDialog<AzioneSuPc>(
      context: context,
      builder: (_) => FinestraPc(pc: pc),
    );
    if (scelta == null || !mounted) return;
    if (scelta == AzioneSuPc.registro) {
      context.go(percorsoRegistroRiga(tabella: 'dispositivo', idRiga: pc.id));
      return;
    }
    final conferma = switch (scelta) {
      AzioneSuPc.rinomina || AzioneSuPc.registro => null,
      AzioneSuPc.cambiaSede =>
        pc.sede ? AzioneConfermaPc.togliSede : AzioneConfermaPc.mettiSede,
      AzioneSuPc.revoca => AzioneConfermaPc.revoca,
      AzioneSuPc.riammetti => AzioneConfermaPc.riammetti,
    };
    await _concludi(
      await showDialog<EsitoPc>(
        context: context,
        builder: (_) => conferma == null
            ? FinestraNomePc(pc: pc)
            : FinestraConfermaPc(pc: pc, azione: conferma),
      ),
    );
  }

  /// Dopo una finestra di scrittura: messaggi e rilettura dell'elenco.
  Future<void> _concludi(EsitoPc? esito) async {
    if (esito == null || !mounted) return;
    final lettura = ref.read(elencoDispositiviProvider.notifier).leggi();
    // I messaggi di prima riguardano azioni di prima.
    setState(_messaggi.clear);
    _aggiungi(esito.errore, errore: true);
    _aggiungi(esito.avviso?.messaggio);
    _aggiungi(esito.conferma);
    await lettura;
  }

  @override
  Widget build(BuildContext context) {
    final stato = ref.watch(elencoDispositiviProvider);
    final idQuestoPc = ref.watch(postazioneProvider).idDispositivo;
    final tema = Theme.of(context);
    final elenco = stato.pc ?? const <Pc>[];

    final intestazione = Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dispositivi', style: tema.textTheme.headlineSmall),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: stato.inLettura
                ? null
                : ref.read(elencoDispositiviProvider.notifier).leggi,
            icon: const Icon(Icons.refresh),
            label: const Text('Aggiorna'),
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
            OutlinedButton(
              onPressed: stato.inLettura
                  ? null
                  : ref.read(elencoDispositiviProvider.notifier).leggi,
              child: const Text('Riprova'),
            ),
          ],
          const SizedBox(height: 16),
          if (stato.pc == null && stato.errore == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (stato.pc != null) ...[
            const _IntestazioneTabella(),
            const Divider(height: 1),
          ],
        ],
      ),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: intestazione),
        if (stato.pc != null && elenco.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nessun PC da mostrare.'),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            sliver: SliverList.builder(
              itemCount: elenco.length,
              itemBuilder: (context, i) => _RigaPc(
                pc: elenco[i],
                inUso: elenco[i].eIlPc(idQuestoPc),
                onTap: () => _apri(elenco[i]),
              ),
            ),
          ),
      ],
    );
  }
}

const _pesi = [4, 1, 2, 2];

class _IntestazioneTabella extends StatelessWidget {
  const _IntestazioneTabella();

  @override
  Widget build(BuildContext context) {
    final stile = Theme.of(context).textTheme.labelLarge;
    const titoli = ['Nome', 'Sede', 'Stato', 'Ultimo uso'];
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

/// Una riga dell'elenco: si apre con il clic o con Invio. I revocati sono in
/// grigio, e lo dice anche lo stato scritto.
class _RigaPc extends StatelessWidget {
  const _RigaPc({required this.pc, required this.inUso, required this.onTap});

  final Pc pc;
  final bool inUso;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final stile = tema.textTheme.bodyMedium?.copyWith(
      color: pc.revocato ? coloreRigaSpenta : null,
    );
    final celle = [
      inUso ? '${pc.nome} (questo PC)' : pc.nome,
      pc.descrizioneSede,
      pc.descrizioneStato,
      pc.descrizioneUltimoUso,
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

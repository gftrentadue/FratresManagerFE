import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../../../core/navigazione/voci_menu.dart';
import '../dati/ricerca_donatori.dart';
import '../dominio/ricerca.dart';

/// La pagina Donatori (DFE-79): un campo solo, con il cursore già dentro, e i
/// risultati mentre si scrive.
class PaginaDonatori extends ConsumerStatefulWidget {
  const PaginaDonatori({super.key});

  @override
  ConsumerState<PaginaDonatori> createState() => _StatoPaginaDonatori();
}

class _StatoPaginaDonatori extends ConsumerState<PaginaDonatori> {
  late final _campo = TextEditingController(
    text: ref.read(ricercaDonatoriProvider).testo,
  );
  final _fuoco = FocusNode();
  bool _inPrimoPiano = false;

  /// Il donatore della riga che ha il cursore, se ce n'è una.
  String? _rigaColCursore;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Con una scheda aperta la pagina resta montata sotto: che si sia tornati
    // lo dice solo la rotta, di nuovo in primo piano.
    final primoPiano = ModalRoute.isCurrentOf(context) ?? true;
    if (primoPiano && !_inPrimoPiano) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _fuoco.requestFocus();
        // Le righe di prima possono essere cambiate.
        ref.read(ricercaDonatoriProvider.notifier).leggi();
      });
    }
    _inPrimoPiano = primoPiano;
  }

  @override
  void dispose() {
    _campo.dispose();
    _fuoco.dispose();
    super.dispose();
  }

  /// Se con righe nuove quella col cursore non è più al suo posto, Flutter lo
  /// porterebbe altrove (su «Nuovo donatore»): si torna nel campo.
  void _seguiCursore(RisultatiRicerca? prima, RisultatiRicerca? dopo) {
    final id = _rigaColCursore;
    if (id == null) return;
    int posto(RisultatiRicerca? r) =>
        r?.risultati.indexWhere((d) => d.id == id) ?? -1;
    if (posto(prima) == posto(dopo)) return;
    _rigaColCursore = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fuoco.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<RisultatiRicerca?>(
      ricercaDonatoriProvider.select((s) => s.risultati),
      _seguiCursore,
    );
    final stato = ref.watch(ricercaDonatoriProvider);
    final ricerca = ref.read(ricercaDonatoriProvider.notifier);
    final tema = Theme.of(context);
    final righe = stato.risultati?.risultati ?? const <DonatoreTrovato>[];

    final intestazione = Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Donatori', style: tema.textTheme.headlineSmall),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              SizedBox(
                width: 480,
                child: TextField(
                  controller: _campo,
                  focusNode: _fuoco,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Cerca un donatore',
                    helperText:
                        'Cognome e nome, codice fiscale, matricola o telefono',
                    helperMaxLines: 2,
                    prefixIcon: Icon(Icons.search),
                  ),
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(lunghezzaMassimaRicerca),
                  ],
                  onChanged: ricerca.scrivi,
                  // Invio cerca senza aspettare e lascia il cursore nel campo.
                  // Non apre una riga: potrebbe essere della ricerca di prima.
                  onEditingComplete: () {},
                  onSubmitted: (_) => ricerca.leggi(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilledButton.icon(
                  onPressed: () => context.go(percorsoNuovoDonatore),
                  icon: const Icon(Icons.person_add),
                  label: const Text('Nuovo donatore'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Sempre alto uguale, perché le righe non si spostino.
          SizedBox(
            height: 4,
            child: stato.inLettura ? const LinearProgressIndicator() : null,
          ),
          const SizedBox(height: 8),
          if (stato.mostraSuggerimento)
            const Text('Scrivi almeno 2 lettere o una matricola.'),
          if (stato.errore case final errore?) ...[
            RiquadroMessaggio(testo: errore.messaggio),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: stato.inLettura ? null : ricerca.leggi,
              child: const Text('Riprova'),
            ),
            if (stato.diAltroTesto && righe.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text(
                'I risultati qui sotto sono della ricerca precedente.',
              ),
            ],
          ],
          if (stato.risultati != null &&
              righe.isEmpty &&
              !stato.diAltroTesto &&
              !stato.inLettura &&
              stato.errore == null)
            const Text('Nessun donatore trovato.'),
          if (righe.isNotEmpty) ...[
            if (stato.risultati!.altri) ...[
              const SizedBox(height: 8),
              const Text('Ci sono altri risultati: precisare la ricerca.'),
            ],
            const SizedBox(height: 8),
            const _IntestazioneTabella(),
            const Divider(height: 1),
          ],
        ],
      ),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: intestazione),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          sliver: SliverList.builder(
            itemCount: righe.length,
            itemBuilder: (context, i) => _RigaDonatore(
              // Il cursore segue il donatore, non il posto: se arrivano righe
              // nuove, Invio non apre la scheda di un altro.
              key: ValueKey(righe[i].id),
              donatore: righe[i],
              onTap: () => context.go(percorsoScheda(righe[i].id)),
              onCursore: (ce) {
                if (ce) {
                  _rigaColCursore = righe[i].id;
                } else if (_rigaColCursore == righe[i].id) {
                  _rigaColCursore = null;
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Le larghezze relative delle colonne.
const _pesi = [2, 5, 2, 3, 2];

class _IntestazioneTabella extends StatelessWidget {
  const _IntestazioneTabella();

  @override
  Widget build(BuildContext context) {
    final stile = Theme.of(context).textTheme.labelLarge;
    return _Colonne([
      for (final titolo in const [
        'Matricola',
        'Cognome e nome',
        'Nato il',
        'Telefono',
        'Stato',
      ])
        Text(titolo, style: stile),
    ]);
  }
}

class _Colonne extends StatelessWidget {
  const _Colonne(this.celle);

  final List<Widget> celle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < celle.length; i++)
          Expanded(
            flex: _pesi[i],
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: celle[i],
            ),
          ),
      ],
    ),
  );
}

/// Una riga: si apre con il clic o con Invio (è un `InkWell` raggiungibile con
/// Tab). I segni stanno sotto il nome, scritti per intero.
class _RigaDonatore extends StatelessWidget {
  const _RigaDonatore({
    super.key,
    required this.donatore,
    required this.onTap,
    required this.onCursore,
  });

  final DonatoreTrovato donatore;
  final VoidCallback onTap;

  /// La riga prende o perde il cursore della tastiera.
  final ValueChanged<bool> onCursore;

  @override
  Widget build(BuildContext context) {
    final nascita = donatore.dataNascita;
    final segni = [
      if (donatore.matricolaUnita case final unita?)
        'matricola $unita unita nella ${donatore.matricola}',
      if (donatore.segno65Anni) '65 anni',
      if (donatore.dataNascitaMancante) 'data di nascita mancante',
    ];
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          onFocusChange: onCursore,
          child: _Colonne([
            Text('${donatore.matricola}'),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(donatore.cognomeNome),
                if (segni.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [for (final segno in segni) _Segno(segno)],
                    ),
                  ),
              ],
            ),
            Text(nascita == null ? '' : testoGiorno(nascita)),
            Text(donatore.telefono ?? ''),
            Text(testoStatoDonatore(donatore.stato)),
          ]),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _Segno extends StatelessWidget {
  const _Segno(this.testo);

  final String testo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tema.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          testo,
          style: tema.textTheme.labelMedium?.copyWith(
            color: tema.colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}

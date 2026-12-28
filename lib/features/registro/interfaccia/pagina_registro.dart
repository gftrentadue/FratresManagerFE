import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../dati/elenco_registro.dart';
import '../dominio/filtri_registro.dart';
import '../dominio/operazioni_registro.dart';
import '../dominio/tabelle_registro.dart';
import '../dominio/voce_registro.dart';
import 'finestra_voce.dart';

const messaggioIntervalloRovesciato = '«Al» viene prima di «Dal».';

/// La pagina Registro, per L1 e amministratore di sistema: elenco a pagine
/// (DFE-65), dettaglio (DFE-66) e filtri (DFE-67).
class PaginaRegistro extends ConsumerStatefulWidget {
  const PaginaRegistro({super.key, this.iniziali = const FiltriRegistro()});

  /// I filtri all'apertura: la riga di «Modifiche nel registro», o nessuno.
  final FiltriRegistro iniziali;

  @override
  ConsumerState<PaginaRegistro> createState() => _StatoPaginaRegistro();
}

class _StatoPaginaRegistro extends ConsumerState<PaginaRegistro> {
  /// I filtri che si stanno scrivendo: valgono dopo «Filtra».
  late FiltriRegistro _bozza = widget.iniziali;

  ElencoRegistro get _elenco =>
      ref.read(elencoRegistroProvider(widget.iniziali).notifier);

  /// Applica [filtri] e li mostra nei campi.
  void _applica(FiltriRegistro filtri) {
    setState(() => _bozza = filtri);
    unawaited(_elenco.applica(filtri));
  }

  void _aggiorna() {
    // Anche l'elenco degli autori, se non era arrivato.
    if (ref.read(autoriRegistroProvider).hasError) {
      ref.invalidate(autoriRegistroProvider);
    }
    unawaited(_elenco.aggiorna());
  }

  Future<void> _apri(VoceRegistro voce) async {
    final soloRiga = await showDialog<bool>(
      context: context,
      builder: (_) => FinestraVoce(voce: voce),
    );
    final riga = voce.riga;
    if (soloRiga != true || riga == null || !mounted) return;
    // Senza gli altri filtri, o la storia della riga sarebbe parziale.
    _applica(FiltriRegistro.riga(tabella: riga.tabella, id: riga.id));
  }

  @override
  Widget build(BuildContext context) {
    final stato = ref.watch(elencoRegistroProvider(widget.iniziali));
    final tema = Theme.of(context);
    final voci = stato.voci ?? const <VoceRegistro>[];
    final rovesciato = _bozza.intervalloRovesciato;
    final riga = stato.filtri.idRiga;

    final intestazione = Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Registro', style: tema.textTheme.headlineSmall),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 360,
                child: _FiltroAutore(
                  scelto: _bozza.idAutore,
                  onScelto: (id) =>
                      setState(() => _bozza = _bozza.conAutore(id)),
                ),
              ),
              SizedBox(
                width: 360,
                child: _Tendina(
                  etichetta: 'Tabella',
                  tutte: 'Tutte',
                  scelta: _bozza.tabella,
                  voci: {
                    ...Map.fromEntries(tabelleInOrdine),
                    // Una tabella sconosciuta, arrivata da una voce.
                    ?_bozza.tabella: nomeTabella(_bozza.tabella),
                  },
                  onScelta: (t) =>
                      setState(() => _bozza = _bozza.conTabella(t)),
                ),
              ),
              SizedBox(
                width: 360,
                child: _Tendina(
                  etichetta: 'Operazione',
                  tutte: 'Tutte',
                  scelta: _bozza.operazione,
                  voci: Map.fromEntries(operazioniInOrdine),
                  onScelta: (o) =>
                      setState(() => _bozza = _bozza.conOperazione(o)),
                ),
              ),
              _CampoGiorno(
                etichetta: 'Dal',
                giorno: _bozza.dal,
                onScelto: (g) => setState(() => _bozza = _bozza.conDal(g)),
              ),
              _CampoGiorno(
                etichetta: 'Al',
                giorno: _bozza.al,
                onScelto: (g) => setState(() => _bozza = _bozza.conAl(g)),
              ),
              FilledButton(
                onPressed: rovesciato ? null : () => _applica(_bozza),
                child: const Text('Filtra'),
              ),
              OutlinedButton(
                onPressed: () => _applica(const FiltriRegistro()),
                child: const Text('Azzera'),
              ),
              OutlinedButton.icon(
                onPressed: stato.inLettura ? null : _aggiorna,
                icon: const Icon(Icons.refresh),
                label: const Text('Aggiorna'),
              ),
            ],
          ),
          if (rovesciato) ...[
            const SizedBox(height: 8),
            Text(
              messaggioIntervalloRovesciato,
              style: tema.textTheme.bodyMedium?.copyWith(
                color: tema.colorScheme.error,
              ),
            ),
          ],
          if (riga != null) ...[
            const SizedBox(height: 12),
            InputChip(
              label: Text(
                'Solo una riga di «${nomeTabella(stato.filtri.tabella)}»: $riga',
              ),
              deleteButtonTooltipMessage: 'Togli il filtro per riga',
              onDeleted: () => _applica(stato.filtri.senzaRiga()),
            ),
          ],
          if (stato.errore case final errore?) ...[
            const SizedBox(height: 12),
            RiquadroMessaggio(testo: errore.messaggio),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: stato.inLettura ? null : _aggiorna,
              child: const Text('Riprova'),
            ),
          ],
          const SizedBox(height: 16),
          if (stato.inLettura && stato.voci == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (voci.isNotEmpty) ...[
            const _IntestazioneTabella(),
            const Divider(height: 1),
          ],
        ],
      ),
    );

    final Widget? coda;
    if (stato.voci == null) {
      coda = null;
    } else if (stato.errorePrecedenti case final errore?) {
      coda = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RiquadroMessaggio(testo: errore.messaggio),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _elenco.precedenti,
            child: const Text('Riprova'),
          ),
        ],
      );
    } else if (stato.inLetturaPrecedenti) {
      coda = const Center(child: CircularProgressIndicator());
    } else if (voci.isEmpty) {
      coda = const Text('Nessuna voce da mostrare.');
    } else if (stato.altre) {
      coda = OutlinedButton(
        onPressed: stato.inLettura ? null : _elenco.precedenti,
        child: const Text('Carica precedenti'),
      );
    } else {
      coda = const Text('Non ci sono altre voci.');
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: intestazione),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverList.builder(
            itemCount: voci.length,
            itemBuilder: (context, i) =>
                _RigaVoce(voce: voci[i], onTap: () => _apri(voci[i])),
          ),
        ),
        if (coda != null)
          SliverPadding(
            padding: const EdgeInsets.all(24),
            sliver: SliverToBoxAdapter(
              child: Align(alignment: Alignment.centerLeft, child: coda),
            ),
          ),
      ],
    );
  }
}

/// La tendina «Autore»: spenta finché l'elenco degli utenti non c'è.
class _FiltroAutore extends ConsumerWidget {
  const _FiltroAutore({required this.scelto, required this.onScelto});

  final String? scelto;
  final ValueChanged<String?> onScelto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final autori = ref.watch(autoriRegistroProvider);
    final elenco = autori.hasError ? null : autori.value;
    final id = scelto;
    return _Tendina(
      etichetta: 'Autore',
      tutte: 'Tutti',
      scelta: id,
      voci: {
        for (final a in elenco ?? const <AutoreRegistro>[]) a.id: a.descrizione,
        if (id != null && !(elenco?.any((a) => a.id == id) ?? false)) id: id,
      },
      onScelta: elenco == null ? null : onScelto,
      nota: autori.hasError ? 'Elenco degli utenti non disponibile' : null,
    );
  }
}

/// Una tendina con la voce «nessun filtro» in testa. Con [onScelta] `null` è
/// spenta.
class _Tendina extends StatelessWidget {
  const _Tendina({
    required this.etichetta,
    required this.tutte,
    required this.scelta,
    required this.voci,
    required this.onScelta,
    this.nota,
  });

  final String etichetta;
  final String tutte;
  final String? scelta;
  final Map<String, String> voci;
  final ValueChanged<String?>? onScelta;
  final String? nota;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(labelText: etichetta, helperText: nota),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String?>(
        value: scelta,
        isExpanded: true,
        isDense: true,
        itemHeight: null,
        items: [
          DropdownMenuItem<String?>(child: Text(tutte)),
          for (final voce in voci.entries)
            DropdownMenuItem<String?>(
              value: voce.key,
              child: Text(voce.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: onScelta,
      ),
    ),
  );
}

/// Un giorno scelto dal calendario, con il modo per toglierlo.
class _CampoGiorno extends StatelessWidget {
  const _CampoGiorno({
    required this.etichetta,
    required this.giorno,
    required this.onScelto,
  });

  final String etichetta;
  final DateTime? giorno;
  final ValueChanged<DateTime?> onScelto;

  Future<void> _scegli(BuildContext context) async {
    final scelto = await showDatePicker(
      context: context,
      // Senza un giorno preselezionato «OK» non sceglierebbe niente.
      initialDate: giorno ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100, 12, 31),
      // Anche il calendario si chiude se la sessione finisce.
      builder: (_, child) => FinestraProtetta(child: child!),
    );
    if (scelto != null && context.mounted) onScelto(scelto);
  }

  @override
  Widget build(BuildContext context) {
    final g = giorno;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: () => _scegli(context),
          icon: const Icon(Icons.event),
          label: Text(g == null ? etichetta : '$etichetta ${testoData(g)}'),
        ),
        if (g != null)
          IconButton(
            tooltip: 'Togli «$etichetta»',
            icon: const Icon(Icons.clear),
            onPressed: () => onScelto(null),
          ),
      ],
    );
  }
}

const _pesi = [3, 3, 2, 3, 3];

class _IntestazioneTabella extends StatelessWidget {
  const _IntestazioneTabella();

  @override
  Widget build(BuildContext context) => _Celle(
    const ['Data e ora', 'Autore', 'PC', 'Operazione', 'Tabella'],
    stile: Theme.of(context).textTheme.labelLarge,
    verticale: 8,
  );
}

/// Una riga dell'elenco: si apre con il clic o con Invio.
class _RigaVoce extends StatelessWidget {
  const _RigaVoce({required this.voce, required this.onTap});

  final VoceRegistro voce;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      InkWell(
        onTap: onTap,
        child: _Celle(
          [
            testoDataOraSecondi(voce.dataOra),
            voce.autore ?? '—',
            voce.pc ?? '—',
            nomeOperazione(voce.operazione),
            nomeTabella(voce.tabella),
          ],
          stile: Theme.of(context).textTheme.bodyMedium,
          verticale: 12,
        ),
      ),
      const Divider(height: 1),
    ],
  );
}

class _Celle extends StatelessWidget {
  const _Celle(this.celle, {required this.stile, required this.verticale});

  final List<String> celle;
  final TextStyle? stile;
  final double verticale;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: verticale, horizontal: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < celle.length; i++)
          Expanded(
            flex: _pesi[i],
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(celle[i], style: stile),
            ),
          ),
      ],
    ),
  );
}

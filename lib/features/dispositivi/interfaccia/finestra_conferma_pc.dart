import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/interfaccia/finestra_conferma.dart';
import '../dati/repository_dispositivi.dart';
import '../dominio/pc.dart';
import 'esito_pc.dart';

/// Le azioni su un PC che chiedono conferma (DFE-63).
enum AzioneConfermaPc {
  mettiSede,
  togliSede,
  revoca,
  riammetti;

  String titolo(Pc pc) => switch (this) {
    mettiSede => 'Mettere «sede» al PC «${pc.nome}»?',
    togliSede => 'Togliere «sede» al PC «${pc.nome}»?',
    revoca => 'Revocare il PC «${pc.nome}»?',
    riammetti => 'Riammettere il PC «${pc.nome}»?',
  };

  String get conseguenze => switch (this) {
    mettiSede =>
      'Quando ci sarà il lavoro senza rete, questo PC potrà tenere una copia '
          'locale dei dati, anche sanitari.',
    togliSede => 'Questo PC non potrà più lavorare senza rete.',
    revoca =>
      'Le sessioni aperte su questo PC si chiudono e da lì non si può più '
          'accedere. Il PC perde il segno «sede».',
    riammetti =>
      'Da questo PC si potrà di nuovo accedere. Torna senza il segno «sede» e '
          'le sessioni di prima restano chiuse.',
  };

  String get fatto => switch (this) {
    mettiSede => '«Sede» messa al PC.',
    togliSede => '«Sede» tolta al PC.',
    revoca => 'PC revocato.',
    riammetti => 'PC riammesso.',
  };

  /// Solo dove il Server può chiedere la conferma del lavoro in sospeso.
  bool get ammetteLavoroInSospeso => this == togliSede || this == revoca;
}

class FinestraConfermaPc extends ConsumerWidget {
  const FinestraConfermaPc({super.key, required this.pc, required this.azione});

  final Pc pc;
  final AzioneConfermaPc azione;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryDispositiviProvider);
    return FinestraConfermaScrittura<EsitoPc>(
      titolo: azione.titolo(pc),
      conseguenze: azione.conseguenze,
      messaggioModificato: messaggioPcModificato,
      // Qualcuno l'ha revocato nel frattempo: si rilegge.
      codiciDiConflitto: const {'PC_REVOCATO'},
      conProcediComunque: azione.ammetteLavoroInSospeso,
      invia: (operazione, conferma) => switch (azione) {
        AzioneConfermaPc.mettiSede ||
        AzioneConfermaPc.togliSede => repository.impostaSede(
          operazione,
          id: pc.id,
          versione: pc.versione,
          sede: azione == AzioneConfermaPc.mettiSede,
          confermaLavoroInSospeso: conferma,
        ),
        AzioneConfermaPc.revoca => repository.revoca(
          operazione,
          id: pc.id,
          versione: pc.versione,
          confermaLavoroInSospeso: conferma,
        ),
        AzioneConfermaPc.riammetti => repository.riammetti(
          operazione,
          id: pc.id,
          versione: pc.versione,
        ),
      },
      riuscita: (risposta) => EsitoPc.riuscita(
        risposta,
        versione: pc.versione,
        conferma: azione.fatto,
      ),
      daControllare: (errore) => EsitoPc(errore: errore),
    );
  }
}

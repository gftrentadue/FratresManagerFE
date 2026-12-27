import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/provider_api.dart';
import '../../../core/interfaccia/azione.dart';
import '../../../core/interfaccia/finestra_protetta.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../../../core/interfaccia/voci_finestra.dart';
import '../dominio/pc.dart';

/// Che cosa l'operatore ha scelto nella finestra «PC».
enum AzioneSuPc { rinomina, cambiaSede, revoca, riammetti, registro }

/// La finestra «PC» (DFE-61, DFE-62): i dati della riga e le azioni. Un'azione
/// non ammessa resta, disattivata, con la ragione scritta sotto.
class FinestraPc extends ConsumerWidget {
  const FinestraPc({super.key, required this.pc});

  final Pc pc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inUso = pc.eIlPc(ref.watch(postazioneProvider).idDispositivo);
    final azioni = azioniPc(pc, inUso: inUso);

    Widget azione(
      String etichetta,
      Azione voce,
      AzioneSuPc scelta, {
      bool principale = false,
    }) => PulsanteAzione(
      etichetta: etichetta,
      azione: voce,
      principale: principale,
      onPressed: () => Navigator.of(context).pop(scelta),
    );

    return FinestraProtetta(
      child: AlertDialog(
        scrollable: true,
        title: const Text('PC'),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DatoFinestra('Nome', inUso ? '${pc.nome} (questo PC)' : pc.nome),
              DatoFinestra('Sede', pc.descrizioneSede),
              DatoFinestra('Stato', pc.descrizioneStato),
              DatoFinestra('Ultimo uso', pc.descrizioneUltimoUso),
              DatoFinestra('Annotato da', pc.annotatoDa ?? '—'),
              DatoFinestra('Annotato il', testoDataOra(pc.annotatoIl)),
              const SizedBox(height: 16),
              azione(
                'Rinomina',
                const Azione.consentita(),
                AzioneSuPc.rinomina,
                principale: true,
              ),
              azione(
                pc.sede ? 'Togli «sede»' : 'Metti «sede»',
                azioni.cambiaSede,
                AzioneSuPc.cambiaSede,
              ),
              if (pc.revocato)
                azione(
                  'Riammetti',
                  const Azione.consentita(),
                  AzioneSuPc.riammetti,
                )
              else
                azione('Revoca', azioni.revoca, AzioneSuPc.revoca),
              azione(
                'Modifiche nel registro',
                const Azione.consentita(),
                AzioneSuPc.registro,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Chiudi'),
          ),
        ],
      ),
    );
  }
}

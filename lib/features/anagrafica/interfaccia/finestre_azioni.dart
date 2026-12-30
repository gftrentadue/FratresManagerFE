/// Le azioni a parte sulla scheda (DFE-82): mai effetto di un'altra modifica.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/interfaccia/finestra_conferma.dart';
import '../../../core/interfaccia/riquadro_messaggio.dart';
import '../../../core/interfaccia/testo_date.dart';
import '../dati/repository_donatori.dart';
import '../dominio/modifica_donatore.dart';
import '../dominio/ricerca.dart';
import '../dominio/scheda.dart';
import '../dominio/testi_scheda.dart';
import 'campi_donatore.dart';
import 'esito_scheda.dart';
import 'finestra_scheda.dart';

const _motivi = ['NON_VIENE_PIU', 'OLTRE_70_ANNI', 'NON_IDONEO_PERMANENTE'];

/// «Cambia stato»: il passaggio a NON_ATTIVO chiede il motivo e dice che cosa
/// comporta, prima della conferma.
class FinestraStato extends StatefulWidget {
  const FinestraStato(this.scheda, {super.key});

  final Scheda scheda;

  @override
  State<FinestraStato> createState() => _StatoFinestraStato();
}

class _StatoFinestraStato extends State<FinestraStato> {
  Scheda get _scheda => widget.scheda;

  /// Quello salvato: `SOSPESO` è calcolato e non si sceglie.
  late String _stato = _scheda.stato;
  late String? _motivo = _scheda.motivoNonAttivo;

  @override
  Widget build(BuildContext context) {
    final passaANonAttivo =
        _scheda.stato != 'NON_ATTIVO' && _stato == 'NON_ATTIVO';
    return FinestraScheda(
      titolo: 'Cambia stato',
      scheda: _scheda,
      cambiati: () => campiStato(_scheda, _stato, _motivo),
      fatto: 'Stato cambiato.',
      etichetta: 'Conferma',
      campi: (bloccato) => [
        CampoScelta<String>(
          etichetta: 'Stato',
          valore: _stato,
          vuoto: null,
          voci: {
            for (final stato in {'ATTIVO', 'NON_ATTIVO', _scheda.stato})
              stato: testoStatoDonatore(stato),
          },
          onChanged: bloccato
              ? null
              : (scelto) => setState(() => _stato = scelto!),
        ),
        if (_stato == 'NON_ATTIVO')
          CampoScelta<String>(
            etichetta: 'Motivo',
            valore: _motivo,
            vuoto: null,
            voci: {
              for (final motivo in {..._motivi, ?_scheda.motivoNonAttivo})
                motivo: testoMotivoNonAttivo(motivo),
            },
            // Una scheda già non attiva può non averlo (dati di Access).
            controlla: (scelto) =>
                scelto == null && passaANonAttivo ? 'Scegli il motivo.' : null,
            onChanged: bloccato
                ? null
                : (scelto) => setState(() => _motivo = scelto),
          ),
        if (passaANonAttivo)
          RiquadroMessaggio(
            testo:
                'Il donatore non si potrà più prenotare. Una sua prenotazione '
                'da contattare o confermata viene annullata.'
                '${_scheda.benemerito ? ' Perde il segno «benemerito».' : ''}',
            errore: false,
          ),
      ],
    );
  }
}

/// «Verifica età fertile», per le sole donne. Nessuna risposta è già scelta:
/// ogni invio registra una verifica, anche con il valore di prima.
class FinestraEtaFertile extends StatefulWidget {
  const FinestraEtaFertile(this.scheda, {super.key});

  final Scheda scheda;

  @override
  State<FinestraEtaFertile> createState() => _StatoFinestraEtaFertile();
}

class _StatoFinestraEtaFertile extends State<FinestraEtaFertile> {
  bool? _scelta;

  @override
  Widget build(BuildContext context) {
    final scheda = widget.scheda;
    final verificata = scheda.etaFertileVerificataIl;
    final adesso = switch (scheda.etaFertile) {
      null => 'non indicata',
      true => 'Sì',
      false => 'No',
    };
    final ultima = verificata == null
        ? 'mai verificata'
        : 'ultima verifica il ${testoGiorno(verificata)}';
    return FinestraScheda(
      titolo: 'Verifica età fertile',
      scheda: scheda,
      cambiati: () => {'eta_fertile': ?_scelta},
      fatto: 'Verifica registrata.',
      etichetta: 'Conferma',
      campi: (bloccato) => [
        Text('Età fertile: $adesso, $ultima.'),
        CampoScelta<bool>(
          etichetta: 'È ancora in età fertile?',
          valore: _scelta,
          vuoto: null,
          voci: const {true: 'Sì', false: 'No'},
          aiuto: 'La verifica si registra con la data di oggi.',
          onChanged: bloccato
              ? null
              : (scelto) => setState(() => _scelta = scelto),
        ),
      ],
    );
  }
}

/// I segni di controllo che si tolgono solo a mano (5.2).
enum SegnoDaTogliere { telefonoDaVerificare, daRivedere }

/// La conferma di «Togli il segno».
class FinestraTogliSegno extends ConsumerWidget {
  const FinestraTogliSegno(this.scheda, this.segno, {super.key});

  final Scheda scheda;
  final SegnoDaTogliere segno;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repository = ref.watch(repositoryDonatoriProvider);
    final (titolo, conseguenze, campi) = switch (segno) {
      SegnoDaTogliere.telefonoDaVerificare => (
        'Togliere il segno «telefono da verificare»?',
        'Telefono: ${scheda.telefono ?? 'nessuno'}. Togli il segno solo se '
            'il numero è stato controllato: non si può rimettere.',
        const <String, Object?>{'telefono_da_verificare': false},
      ),
      SegnoDaTogliere.daRivedere => (
        'Togliere il segno «da rivedere»?',
        'Controllo da fare: ${scheda.daRivedere}. Togli il segno solo se è '
            'fatto: non si può rimettere.',
        const <String, Object?>{'da_rivedere': null},
      ),
    };
    return FinestraConfermaScrittura<EsitoScheda>(
      titolo: titolo,
      conseguenze: conseguenze,
      messaggioModificato: messaggioSchedaModificata,
      messaggioIncerto: messaggioModificaIncerta,
      codiciDiConflitto: codiciSchedaCambiata,
      conProcediComunque: false,
      invia: (operazione, _) => repository.modifica(
        operazione,
        id: scheda.id,
        versione: scheda.versione,
        campi: campi,
      ),
      riuscita: (risposta) => EsitoScheda.riuscita(
        risposta,
        letta: scheda,
        campi: campi,
        fatto: 'Segno tolto.',
      ),
      daControllare: (errore) => EsitoScheda(errore: errore),
    );
  }
}

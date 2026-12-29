import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/data_api.dart';
import 'testo_date.dart';

/// La data di oggi secondo il PC, nella barra in fondo (DFE-90). Stato e
/// idoneità li calcola il Server con il suo giorno: di norma è lo stesso, non
/// se l'orologio del PC è sbagliato. Il gestionale resta aperto anche oltre la
/// mezzanotte e il PC può andare in sospensione: la data si ricontrolla ogni
/// [intervallo].
class DataDiOggi extends StatefulWidget {
  const DataDiOggi({super.key, this.orologio = DateTime.now});

  /// Sostituito nelle prove.
  final DateTime Function() orologio;

  static const intervallo = Duration(minutes: 1);

  @override
  State<DataDiOggi> createState() => _StatoDataDiOggi();
}

class _StatoDataDiOggi extends State<DataDiOggi> {
  late Giorno _oggi = _leggi();
  late final Timer _timer;

  Giorno _leggi() => Giorno.daData(widget.orologio());

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(DataDiOggi.intervallo, (_) {
      final oggi = _leggi();
      if (oggi != _oggi) setState(() => _oggi = oggi);
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    'Oggi: ${testoGiorno(_oggi)}',
    maxLines: 1,
    style: Theme.of(context).textTheme.labelMedium,
  );
}

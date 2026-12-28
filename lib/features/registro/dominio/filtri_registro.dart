/// I filtri del registro (DFE-67). Si sommano; senza nessuno si vede tutto.
///
/// La riga si indica sempre insieme alla tabella: l'API rifiuta `id_riga` da
/// sola.
final class FiltriRegistro {
  const FiltriRegistro({
    this.idAutore,
    this.tabella,
    this.idRiga,
    this.operazione,
    this.dal,
    this.al,
  }) : assert(idRiga == null || tabella != null);

  /// Il filtro sulla storia di una riga, senza altri filtri.
  const FiltriRegistro.riga({required String this.tabella, required String id})
    : idRiga = id,
      idAutore = null,
      operazione = null,
      dal = null,
      al = null;

  /// Dai parametri di `/registro?tabella=…&id_riga=…`; con uno solo dei due,
  /// o nessuno, non si filtra.
  factory FiltriRegistro.daIndirizzo(Map<String, String> parametri) {
    final tabella = parametri['tabella'];
    final id = parametri['id_riga'];
    return tabella == null || id == null
        ? const FiltriRegistro()
        : FiltriRegistro.riga(tabella: tabella, id: id);
  }

  final String? idAutore;
  final String? tabella;
  final String? idRiga;

  /// Il valore del contratto, non il nome in italiano.
  final String? operazione;

  /// Giorni (conta solo la data); «al» è compreso.
  final DateTime? dal;
  final DateTime? al;

  /// «Al» prima di «Dal»: non si cerca.
  bool get intervalloRovesciato {
    final d = dal;
    final a = al;
    return d != null && a != null && a.isBefore(d);
  }

  FiltriRegistro conAutore(String? id) => FiltriRegistro(
    idAutore: id,
    tabella: tabella,
    idRiga: idRiga,
    operazione: operazione,
    dal: dal,
    al: al,
  );

  /// Cambiando tabella il filtro per riga non ha più senso e si toglie.
  FiltriRegistro conTabella(String? nuova) => FiltriRegistro(
    idAutore: idAutore,
    tabella: nuova,
    idRiga: nuova == tabella ? idRiga : null,
    operazione: operazione,
    dal: dal,
    al: al,
  );

  FiltriRegistro conDal(DateTime? giorno) => FiltriRegistro(
    idAutore: idAutore,
    tabella: tabella,
    idRiga: idRiga,
    operazione: operazione,
    dal: giorno,
    al: al,
  );

  FiltriRegistro conAl(DateTime? giorno) => FiltriRegistro(
    idAutore: idAutore,
    tabella: tabella,
    idRiga: idRiga,
    operazione: operazione,
    dal: dal,
    al: giorno,
  );

  FiltriRegistro conOperazione(String? nuova) => FiltriRegistro(
    idAutore: idAutore,
    tabella: tabella,
    idRiga: idRiga,
    operazione: nuova,
    dal: dal,
    al: al,
  );

  FiltriRegistro senzaRiga() => FiltriRegistro(
    idAutore: idAutore,
    tabella: tabella,
    operazione: operazione,
    dal: dal,
    al: al,
  );

  @override
  bool operator ==(Object other) =>
      other is FiltriRegistro &&
      other.idAutore == idAutore &&
      other.tabella == tabella &&
      other.idRiga == idRiga &&
      other.operazione == operazione &&
      other.dal == dal &&
      other.al == al;

  @override
  int get hashCode =>
      Object.hash(idAutore, tabella, idRiga, operazione, dal, al);
}

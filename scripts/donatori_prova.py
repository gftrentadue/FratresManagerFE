"""Donatori inventati per le prove a mano del client, nel database di sviluppo.

Passano dalle stesse funzioni dell'API (controlli, matricola dal contatore, registro), quindi
rispettano le regole del database e del Server. Si può rilanciare: le schede già presenti
(stesso codice fiscale) non si ripetono né si riportano com'erano. A poche di loro aggiunge la
storia (periodi, donazioni, consensi, avvisi), se non ce l'hanno: le date sono relative a oggi.
Le sole cose scritte senza l'API sono il comune inventato, gli avvisi e i segni di controllo,
che dall'API non si creano. Accetta solo il database locale «fratres_dev». Usa il codice del
backend: si lancia con `scripts\\donatori_prova.ps1`.
"""

import unicodedata
import uuid
from datetime import UTC, date, datetime, timedelta
from types import SimpleNamespace

from sqlalchemy import select
from sqlalchemy.orm import Session

from fratres.api.permessi import Chiamante
from fratres.api.rotte.consensi import NuovoConsenso, inserisci_consenso
from fratres.api.rotte.donatori import (
    ModificaDonatore,
    NuovoDonatore,
    inserisci_donatore,
    modifica_donatore,
)
from fratres.api.rotte.donazioni import NuovaDonazione, inserisci_donazione
from fratres.api.rotte.periodi import NuovoPeriodo, inserisci_periodo
from fratres.api.scrittura import Scrittura
from fratres.db.modelli import (
    CentroRaccolta,
    Comune,
    Consenso,
    Dispositivo,
    Donatore,
    Donazione,
    MotivoNonDisponibilita,
    PeriodoNonDisponibilita,
    Segnalazione,
    TipoDonazione,
    Utente,
)
from fratres.db.sessione import crea_engine
from fratres.dominio.codice_fiscale import carattere_di_controllo, e_valido
from fratres.dominio.tempo import oggi_italiano

NOMI_M = (
    "Aldo Bruno Carlo Dario Elio Franco Gino Ivo Luca Marco Nino Oreste Piero Remo "
    "Sandro Teo Ugo Valerio Walter Alfio Boris Cesare Diego Enzo Fabio Guido Ilario Lino"
).split()
NOMI_F = (
    "Ada Bice Carla Dora Elsa Flora Gina Ines Lia Mara Nina Olga Pia Rita "
    "Sara Tea Uma Vera Wanda Alma Berta Clara Dina Eva Fiamma Greta Irma"
).split()


def lettere(testo: str) -> str:
    """Solo le lettere da A a Z, maiuscole e senza accenti."""
    scomposto = unicodedata.normalize("NFKD", testo.upper())
    return "".join(c for c in scomposto if "A" <= c <= "Z")


def codice_fiscale(cognome: str, nome: str, nascita: date, sesso: str) -> str:
    """Coerente con nome, data e sesso; il comune «X001» non esiste."""

    def divise(testo: str) -> tuple[str, str]:
        tutte = lettere(testo)
        return (
            "".join(c for c in tutte if c not in "AEIOU"),
            "".join(c for c in tutte if c in "AEIOU"),
        )

    consonanti, vocali = divise(cognome)
    parte_cognome = (consonanti + vocali + "XXX")[:3]
    consonanti, vocali = divise(nome)
    if len(consonanti) >= 4:
        consonanti = consonanti[0] + consonanti[2:4]
    parte_nome = (consonanti + vocali + "XXX")[:3]
    giorno = nascita.day + (40 if sesso == "F" else 0)
    primi = (
        f"{parte_cognome}{parte_nome}{nascita.year % 100:02d}"
        f"{'ABCDEHLMPRST'[nascita.month - 1]}{giorno:02d}X001"
    )
    codice = primi + carattere_di_controllo(primi)
    assert e_valido(codice), codice
    return codice


def scheda(
    i: int,
    cognome: str,
    nome: str,
    sesso: str,
    nascita: date,
    **altro: object,
) -> dict[str, object]:
    """Una scheda completa; i campi in «altro» sostituiscono quelli, «None» li toglie."""
    email = f"{lettere(nome)}.{lettere(cognome)}@example.com".lower()
    dati: dict[str, object] = {
        "cognome": cognome,
        "nome": nome,
        "sesso": sesso,
        "data_nascita": nascita.isoformat(),
        "codice_fiscale": codice_fiscale(cognome, nome, nascita, sesso),
        "indirizzo": "Via di Prova",
        "civico": str(i + 1),
        "cap": "00000",
        "comune_residenza": "Borgo di Prova",
        "telefono": f"000 100 {i:04d}",
        "email": email,
        "gruppo_sanguigno": ("0", "A", "B", "AB", None)[i % 5],
        "fattore_rh": ("+", "-", None)[i % 3],
        "giorni_preferiti": (None, 96, 112, 31)[i % 4],
        "consenso_privacy_il": "2025-01-15",
        "note": "Scheda inventata per le prove.",
    }
    dati.update(altro)
    return {chiave: valore for chiave, valore in dati.items() if valore is not None}


def schede() -> list[tuple[dict[str, object], str | None]]:
    """Le schede da creare, con il motivo per quelle che poi diventano non attive."""
    casi: list[tuple[dict[str, object], str | None]] = [
        (scheda(1, "D'Àlbero", "Giulia", "F", date(1988, 4, 12)), None),
        (scheda(2, "Di Collaudo", "Nicolò", "M", date(1979, 11, 3)), None),
        (scheda(3, "Fittizio", "Anselmo", "M", date(1959, 2, 20)), None),
        (scheda(4, "Fittizio", "Berenice", "F", date(1961, 3, 15)), None),
        (scheda(5, "Senzadata", "Piero", "M", date(1980, 6, 1), data_nascita=None), None),
        (scheda(6, "Nonattivo", "Mario", "M", date(1975, 9, 9)), "NON_VIENE_PIU"),
        (scheda(7, "Nonattivo", "Rosa", "F", date(1950, 1, 30)), "OLTRE_70_ANNI"),
        (scheda(8, "Senzatelefono", "Anna", "F", date(1992, 7, 7), telefono=None), None),
        (
            scheda(9, "Duetelefoni", "Elia", "M", date(1985, 5, 5), telefono_2="000 200 0009"),
            None,
        ),
        (
            {
                "cognome": "Solonome",
                "nome": "Ciro",
                "codice_fiscale": codice_fiscale("Solonome", "Ciro", date(1990, 10, 10), "M"),
            },
            None,
        ),
    ]
    # Più di 50 con lo stesso cognome, per «Ci sono altri risultati».
    omonimi = [(n, "M") for n in NOMI_M] + [(n, "F") for n in NOMI_F]
    for i, (nome, sesso) in enumerate(omonimi):
        nascita = date(1962 + i % 43, 1 + i % 12, 1 + i % 28)
        casi.append((scheda(100 + i, "Esempio", nome, sesso, nascita), None))
    return casi


# I comuni inventati delle prove di integrazione (README del backend): quelli veri arrivano
# con la migrazione. Gli ultimi due sono omonimi.
COMUNI = {
    "X001": "Borgo di Prova",
    "X002": "Borgo Sintetico",
    "X003": "Città Esempio",
    "X004": "Sant'Esempio di Prova",
    "X005": "Castro di Prova",
    "X006": "Castro di Prova",
}


def storia(db: Session, chi: Chiamante) -> list[str]:
    """Dà a poche schede inventate periodi, donazioni, consensi, avvisi e segni di controllo.
    Aggiunge solo ciò che manca; restituisce che cosa ha aggiunto."""
    ora = datetime.now(UTC)
    oggi = oggi_italiano(ora)
    aggiunte: list[str] = []

    def scrittura() -> Scrittura:
        return Scrittura(db, chi, ora, uuid.uuid4())

    def scheda_di_prova(indice: int) -> Donatore | None:
        """Solo per codice fiscale inventato: le altre schede non si toccano."""
        codice = schede()[indice][0]["codice_fiscale"]
        return db.scalars(
            select(Donatore).where(
                Donatore.codice_fiscale == codice, Donatore.eliminato_il.is_(None)
            )
        ).first()

    giulia, nicolo, anselmo, berenice, piero = (scheda_di_prova(i) for i in range(5))

    for codice, nome in COMUNI.items():
        if db.get(Comune, codice) is None:
            db.add(Comune(codice_catastale=codice, nome=nome))
            db.flush()
            aggiunte.append(f"comune {codice}")
    if giulia is not None and giulia.luogo_nascita_codice is None:
        giulia.luogo_nascita_codice = "X001"
        aggiunte.append("luogo di nascita")
    if piero is not None and piero.da_rivedere is None:
        piero.da_rivedere = "Controllo di prova"
        piero.telefono_da_verificare = True
        aggiunte.append("segni di controllo")
    db.flush()

    def periodo(donatore: Donatore | None, categoria: str, dal: int, al: int) -> None:
        if donatore is None:
            return
        in_corso = db.scalar(
            select(PeriodoNonDisponibilita.id).where(
                PeriodoNonDisponibilita.donatore_id == donatore.id,
                PeriodoNonDisponibilita.eliminato_il.is_(None),
                PeriodoNonDisponibilita.data_fine >= oggi,
            )
        )
        if in_corso is not None:
            return
        motivo = db.scalars(
            select(MotivoNonDisponibilita)
            .where(
                MotivoNonDisponibilita.categoria == categoria,
                MotivoNonDisponibilita.automatico.is_(False),
                MotivoNonDisponibilita.eliminato_il.is_(None),
            )
            .order_by(MotivoNonDisponibilita.descrizione)
        ).first()
        if motivo is None:
            return
        inserisci_periodo(
            donatore.id,
            NuovoPeriodo.model_validate(
                {
                    "motivo_id": motivo.id,
                    "data_inizio": oggi + timedelta(days=dal),
                    "data_fine": oggi + timedelta(days=al),
                    "note": "Periodo inventato per le prove.",
                    "ora_modifica": ora,
                }
            ),
            scrittura(),
        )
        aggiunte.append(f"periodo {categoria.lower()}")

    periodo(giulia, "SANITARIO", -10, 45)
    periodo(nicolo, "PERSONALE", -3, 20)

    sede = db.scalars(
        select(CentroRaccolta.id).where(
            CentroRaccolta.tipo == "SEDE",
            CentroRaccolta.attivo,
            CentroRaccolta.eliminato_il.is_(None),
        )
    ).first()
    tipi = {
        t.codice: t.id
        for t in db.scalars(select(TipoDonazione).where(TipoDonazione.eliminato_il.is_(None)))
    }

    def donazioni(donatore: Donatore | None, elenco: list[tuple[int, str]]) -> None:
        if donatore is None:
            return
        presente = db.scalar(select(Donazione.id).where(Donazione.donatore_id == donatore.id))
        if presente is not None:
            return
        for giorni_fa, codice in elenco:
            if codice not in tipi:
                continue
            inserisci_donazione(
                donatore.id,
                NuovaDonazione.model_validate(
                    {
                        "data": oggi - timedelta(days=giorni_fa),
                        "tipo_donazione_id": tipi[codice],
                        "centro_id": sede,
                        "nota": "Donazione inventata per le prove.",
                        "ora_modifica": ora,
                    }
                ),
                scrittura(),
            )
            aggiunte.append("donazione")

    donazioni(giulia, [(200, "SANGUE_INTERO"), (420, "PLASMA"), (4000, "GLOBULI_BIANCHI")])
    donazioni(anselmo, [(150 + 120 * i, "SANGUE_INTERO") for i in range(12)])
    # Recente: oggi non è idonea per l'intervallo.
    donazioni(berenice, [(20, "SANGUE_INTERO")])

    def consenso(
        donatore: Donatore | None, canale: str, tipo: str, stato: str, modo: str | None
    ) -> None:
        if donatore is None:
            return
        presente = db.scalar(
            select(Consenso.id).where(
                Consenso.donatore_id == donatore.id,
                Consenso.canale == canale,
                Consenso.tipo == tipo,
            )
        )
        if presente is not None:
            return
        inserisci_consenso(
            donatore.id,
            NuovoConsenso.model_validate(
                {
                    "canale": canale,
                    "tipo": tipo,
                    "stato": stato,
                    "raccolto_il": oggi - timedelta(days=60) if modo else None,
                    "modo": modo,
                    "ora_modifica": ora,
                }
            ),
            scrittura(),
        )
        aggiunte.append("consenso")

    consenso(giulia, "WHATSAPP", "PRENOTAZIONE", "SI", "MODULO")
    consenso(giulia, "EMAIL", "GENERALI", "NO", None)

    def avviso(donatore: Donatore | None, anni: int, gestito: bool) -> None:
        if donatore is None or donatore.data_nascita is None:
            return
        tipo = f"ETA_{anni}"
        presente = db.scalar(
            select(Segnalazione.id).where(
                Segnalazione.donatore_id == donatore.id, Segnalazione.tipo == tipo
            )
        )
        if presente is not None:
            return
        nascita = donatore.data_nascita
        db.add(
            Segnalazione(
                tipo=tipo,
                donatore_id=donatore.id,
                riferimento=nascita.replace(year=nascita.year + anni).isoformat(),
                gestita_da=chi.utente.id if gestito else None,
                gestita_il=ora if gestito else None,
                nota="Nota inventata per le prove." if gestito else None,
            )
        )
        aggiunte.append("avviso")

    avviso(anselmo, 60, True)
    avviso(anselmo, 65, False)
    return aggiunte


def main() -> None:
    engine = crea_engine()
    url = engine.url
    if url.database != "fratres_dev" or url.host not in ("localhost", "127.0.0.1"):
        raise SystemExit(f"Rifiutato: serve «fratres_dev» in locale, non «{url.database}».")

    with Session(engine) as db, db.begin():
        utente = db.scalars(
            select(Utente).where(
                Utente.ruolo == "AMMINISTRATORE_SISTEMA",
                Utente.attivo,
                Utente.eliminato_il.is_(None),
            )
        ).first()
        pc = db.scalars(select(Dispositivo).where(Dispositivo.revocato_il.is_(None))).first()
        if utente is None or pc is None:
            raise SystemExit("Servono un amministratore attivo e un PC già annotato.")
        chi = Chiamante(utente, SimpleNamespace(dispositivo_id=pc.id))

        presenti = set(
            db.scalars(select(Donatore.codice_fiscale).where(Donatore.eliminato_il.is_(None)))
        )
        create: list[int] = []
        saltate = 0
        for dati, motivo in schede():
            if dati["codice_fiscale"] in presenti:
                saltate += 1
                continue
            ora = datetime.now(UTC)
            nuovo = inserisci_donatore(
                NuovoDonatore.model_validate(dati | {"ora_modifica": ora}),
                Scrittura(db, chi, ora, uuid.uuid4()),
            )
            create.append(nuovo.matricola)
            if motivo is not None:
                modifica_donatore(
                    uuid.UUID(nuovo.id),
                    ModificaDonatore.model_validate(
                        {
                            "stato": "NON_ATTIVO",
                            "motivo_non_attivo": motivo,
                            "versione": nuovo.versione,
                            "ora_modifica": ora,
                        }
                    ),
                    Scrittura(db, chi, ora, uuid.uuid4()),
                )

        db.flush()
        aggiunte = storia(db, chi)

    intervallo = f" (matricole {min(create)}-{max(create)})" if create else ""
    print(f"Create {len(create)} schede{intervallo}; già presenti: {saltate}.")
    print(f"Storia: {len(aggiunte)} aggiunte.")


if __name__ == "__main__":
    main()

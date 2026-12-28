import 'package:material_ui/material_ui.dart';

/// Tutti i colori scelti da noi stanno in questo file (DFE-52): per cambiare
/// l'aspetto del gestionale basta modificare qui.

/// Il colore da cui Material 3 ricava tutta la tavolozza (`fromSeed`). Il rosso
/// non si usa: è riservato a ciò che è un problema, così un errore non si
/// confonde con un pulsante.
const coloreSeme = Color(0xFF1F5A8C);

/// Le righe spente degli elenchi: PC revocati e utenze disattivate (DFE-76).
/// Molto più tenue del testo, con contrasto di almeno 3:1 sullo sfondo (sotto il
/// 4,5:1 delle righe normali, scelta dell'utente del 28/12/2026).
const coloreRigaSpenta = Color(0xFF8A8D94);

/// Collegato al Server (barra in fondo, DFE-35).
const coloreCollegato = Color(0xFF388E3C);

/// Collegamento in verifica (barra in fondo).
const coloreInVerifica = Color(0xFFFFA000);

/// Non collegato al Server (barra in fondo).
const coloreNonCollegato = Color(0xFFD32F2F);

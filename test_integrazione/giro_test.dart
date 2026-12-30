/// Il giro delle prove di integrazione (DFE-18), da lanciare con
/// `scripts\integrazione.ps1`. L'ordine conta: il primo accesso
/// dell'amministratore si fa una volta sola, e il registro va per ultimo.
///
/// Ogni fase aggiunge i suoi casi in `casi/`.
library;

import 'casi/accesso.dart';
import 'casi/dispositivi.dart';
import 'casi/donatori.dart';
import 'casi/elenchi.dart';
import 'casi/inserimento.dart';
import 'casi/modifica.dart';
import 'casi/registro.dart';
import 'casi/scheda.dart';
import 'casi/utenze.dart';

void main() {
  proveAccesso();
  proveUtenze();
  proveDispositivi();
  proveElenchi();
  proveDonatori();
  proveScheda();
  proveInserimento();
  proveModifica();
  proveRegistro();
}

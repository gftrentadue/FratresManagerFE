/// Gli stessi livelli ammessi da `utente.scala_testo` (RF-21, RNF-13).
const livelliScalaTesto = [85, 100, 115, 130, 150];

/// La scala senza sessione e di ogni utente nuovo (DFE-45).
const scalaTestoPredefinita = 100;

/// Il livello dopo [scala] nella direzione [passo] (+1 più grande, −1 più
/// piccolo), o `null` se si è già all'estremo. Un valore che non è un livello
/// parte dal predefinito.
int? livelloVicino(int scala, int passo) {
  var posizione = livelliScalaTesto.indexOf(scala);
  if (posizione < 0) {
    posizione = livelliScalaTesto.indexOf(scalaTestoPredefinita);
  }
  final nuova = posizione + passo;
  if (nuova < 0 || nuova >= livelliScalaTesto.length) return null;
  return livelliScalaTesto[nuova];
}

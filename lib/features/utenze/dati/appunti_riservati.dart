import 'package:flutter/services.dart';

/// Gli appunti per il codice di primo accesso (DFE-74). `Clipboard.setData` lo
/// lascerebbe nella cronologia di Windows (Win+V): la parte nativa,
/// `windows/runner/appunti_riservati.cpp`, lo esclude dalla cronologia e dagli
/// appunti nel cloud.
const canaleAppunti = MethodChannel('fratres_manager/appunti_riservati');

/// Copia [testo]. Solleva se Windows non concede gli appunti: non c'è un
/// ripiego, perché quello di Flutter metterebbe il codice nella cronologia.
Future<void> copiaRiservata(String testo) =>
    canaleAppunti.invokeMethod<void>('copia', testo);

/// Svuota gli appunti, ma solo se contengono ancora [testo] (DFE-59). Non
/// solleva: se gli appunti sono occupati non c'è altro da fare.
Future<void> svuotaAppuntiSe(String testo) async {
  try {
    final attuale = await Clipboard.getData(Clipboard.kTextPlain);
    if (attuale?.text != testo) return;
    await canaleAppunti.invokeMethod<void>('svuota');
  } on Exception {
    // Nessun messaggio: la finestra del codice è già chiusa.
  }
}

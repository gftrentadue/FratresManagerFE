import 'package:flutter/services.dart';

/// Che cosa fa una combinazione di tasti sulla scala (DFE-48).
enum AzioneScala { ingrandisci, riduci, ripristina }

final _tastiPiu = {
  LogicalKeyboardKey.add,
  LogicalKeyboardKey.equal,
  LogicalKeyboardKey.numpadAdd,
};
final _tastiMeno = {
  LogicalKeyboardKey.minus,
  LogicalKeyboardKey.numpadSubtract,
};
final _tastiZero = {LogicalKeyboardKey.digit0, LogicalKeyboardKey.numpad0};

/// L'azione di [tasto] con Ctrl premuto, o `null` se non è una delle tre
/// scorciatoie.
///
/// Con Alt premuto non scatta mai: sulla tastiera italiana AltGr è Ctrl+Alt e
/// serve per scrivere caratteri come `[` e `@`. Maiusc si accetta perché sulla
/// tastiera americana il «+» è Ctrl+Maiusc+= .
AzioneScala? azioneScorciatoia(
  LogicalKeyboardKey tasto, {
  required bool control,
  required bool alt,
  required bool meta,
}) {
  if (!control || alt || meta) return null;
  if (_tastiPiu.contains(tasto)) return AzioneScala.ingrandisci;
  if (_tastiMeno.contains(tasto)) return AzioneScala.riduci;
  if (_tastiZero.contains(tasto)) return AzioneScala.ripristina;
  return null;
}

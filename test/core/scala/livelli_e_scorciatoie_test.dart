import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/scala/livelli_scala.dart';
import 'package:fratres_manager/core/scala/scorciatoie_scala.dart';

void main() {
  group('livelli della scala', () {
    test('sono quelli di RNF-13 e il predefinito è 100', () {
      expect(livelliScalaTesto, [85, 100, 115, 130, 150]);
      expect(scalaTestoPredefinita, 100);
    });

    test('un livello alla volta, fermi agli estremi', () {
      expect(livelloVicino(100, 1), 115);
      expect(livelloVicino(100, -1), 85);
      expect(livelloVicino(130, 1), 150);
      expect(livelloVicino(150, 1), isNull);
      expect(livelloVicino(85, -1), isNull);
    });

    test('un valore che non è un livello parte dal predefinito', () {
      expect(livelloVicino(90, 1), 115);
      expect(livelloVicino(90, -1), 85);
    });
  });

  group('scorciatoie (DFE-48)', () {
    AzioneScala? con(
      LogicalKeyboardKey tasto, {
      bool control = true,
      bool alt = false,
      bool meta = false,
    }) => azioneScorciatoia(tasto, control: control, alt: alt, meta: meta);

    test('«+» sulla tastiera italiana, americana e sul tastierino', () {
      expect(con(LogicalKeyboardKey.add), AzioneScala.ingrandisci);
      expect(con(LogicalKeyboardKey.equal), AzioneScala.ingrandisci);
      expect(con(LogicalKeyboardKey.numpadAdd), AzioneScala.ingrandisci);
    });

    test('«−» sul tasto e sul tastierino', () {
      expect(con(LogicalKeyboardKey.minus), AzioneScala.riduci);
      expect(con(LogicalKeyboardKey.numpadSubtract), AzioneScala.riduci);
    });

    test('«0» sul tasto e sul tastierino', () {
      expect(con(LogicalKeyboardKey.digit0), AzioneScala.ripristina);
      expect(con(LogicalKeyboardKey.numpad0), AzioneScala.ripristina);
    });

    test('senza Ctrl non scatta', () {
      expect(con(LogicalKeyboardKey.add, control: false), isNull);
      expect(con(LogicalKeyboardKey.minus, control: false), isNull);
      expect(con(LogicalKeyboardKey.digit0, control: false), isNull);
    });

    test('con Alt (su tastiera italiana AltGr è Ctrl+Alt) non scatta', () {
      expect(con(LogicalKeyboardKey.add, alt: true), isNull);
      expect(con(LogicalKeyboardKey.minus, alt: true), isNull);
      expect(con(LogicalKeyboardKey.digit0, alt: true), isNull);
    });

    test('con il tasto Windows non scatta', () {
      expect(con(LogicalKeyboardKey.add, meta: true), isNull);
    });

    test('gli altri tasti con Ctrl non sono scorciatoie della scala', () {
      expect(con(LogicalKeyboardKey.keyC), isNull);
      expect(con(LogicalKeyboardKey.digit1), isNull);
    });
  });
}

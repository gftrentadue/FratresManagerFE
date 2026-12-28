import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/tema/colori.dart';
import 'package:fratres_manager/core/tema/tema.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/accesso/prova_app.dart';
import '../api/server_finto.dart';

double _luminanza(Color c) {
  double canale(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canale(c.r) + 0.7152 * canale(c.g) + 0.0722 * canale(c.b);
}

/// Il rapporto di contrasto WCAG tra due colori.
double contrasto(Color a, Color b) {
  final la = _luminanza(a);
  final lb = _luminanza(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('tema (DFE-52)', () {
    final tema = temaApp();
    final c = tema.colorScheme;

    test('è Material 3, chiaro e denso', () {
      expect(tema.useMaterial3, isTrue);
      expect(c.brightness, Brightness.light);
      expect(tema.visualDensity, VisualDensity.compact);
    });

    test('i colori della barra e il seme stanno in colori.dart', () {
      expect(coloreSeme, const Color(0xFF1F5A8C));
      expect(c.primary, isNot(coloreNonCollegato));
    });

    test('le coppie principali hanno contrasto di almeno 4,5:1', () {
      final coppie = {
        'testo su sfondo': (c.onSurface, c.surface),
        'testo su primario': (c.onPrimary, c.primary),
        'testo su errore': (c.onError, c.error),
        'testo su contenitore errore': (c.onErrorContainer, c.errorContainer),
        'testo su contenitore': (c.onSurface, c.surfaceContainerHighest),
        'avviso (errore su contenitore)': (c.error, c.surfaceContainerHighest),
        'testo su secondario': (c.onSecondary, c.secondary),
      };
      for (final MapEntry(key: nome, value: (sopra, sotto)) in coppie.entries) {
        expect(
          contrasto(sopra, sotto),
          greaterThanOrEqualTo(4.5),
          reason: nome,
        );
      }
    });

    test('il grigio delle righe spente si legge e si distingue (DFE-76)', () {
      expect(
        contrasto(coloreRigaSpenta, c.surface),
        greaterThanOrEqualTo(3),
        reason: 'ancora leggibile sullo sfondo',
      );
      // Il difetto era un grigio quasi uguale al testo normale.
      expect(
        contrasto(coloreRigaSpenta, c.onSurface),
        greaterThanOrEqualTo(3),
        reason: 'diverso dal testo normale',
      );
    });

    test('il colore principale non si confonde con quello dei problemi', () {
      final primario = HSLColor.fromColor(c.primary);
      final errore = HSLColor.fromColor(c.error);
      final distanza = (primario.hue - errore.hue).abs();
      expect(math.min(distanza, 360 - distanza), greaterThan(60));
    });

    test('i colori della barra si distinguono tra loro', () {
      final colori = {coloreCollegato, coloreInVerifica, coloreNonCollegato};
      expect(colori, hasLength(3));
    });
  });

  group('lingua (DFE-52)', () {
    testWidgets('l\'app è in italiano, anche nei menu dei campi di testo', (
      tester,
    ) async {
      await apriApp(tester, ServerPerPercorso({}));

      final contesto = tester.element(find.byType(Scaffold).first);
      expect(Localizations.localeOf(contesto), const Locale('it'));
      final l = MaterialLocalizations.of(contesto);
      expect(l.copyButtonLabel, 'Copia');
      expect(l.pasteButtonLabel, 'Incolla');
      expect(l.cutButtonLabel, 'Taglia');
      expect(l.selectAllButtonLabel, 'Seleziona tutto');
    });

    testWidgets('segue il tema chiaro anche se Windows è scuro', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await apriApp(tester, ServerPerPercorso({}));

      final contesto = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(contesto).brightness, Brightness.light);
    });

    testWidgets('il pallino «Collegato» usa il colore di colori.dart', (
      tester,
    ) async {
      await apriApp(tester, ServerPerPercorso({}));

      final pallino = tester.widget<Container>(
        find.byKey(const ValueKey('pallino-connessione')),
      );
      final decorazione = pallino.decoration! as BoxDecoration;
      expect(decorazione.color, coloreCollegato);
    });
  });
}

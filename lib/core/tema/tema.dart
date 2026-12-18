import 'package:material_ui/material_ui.dart';

import 'colori.dart';

/// Il tema dell'app (DFE-17, DFE-52): Material 3, solo chiaro (non segue le
/// impostazioni scure di Windows), denso come si usa su un desktop.
ThemeData temaApp() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: coloreSeme,
    brightness: Brightness.light,
  ),
  visualDensity: VisualDensity.compact,
);

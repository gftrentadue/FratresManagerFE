import 'package:material_ui/material_ui.dart';

// Punto di avvio provvisorio (FE-1, P2): guscio, tema, router e scala arrivano in P8.
void main() {
  runApp(
    const MaterialApp(
      title: 'Fratres Manager',
      home: Scaffold(body: Center(child: Text('Fratres Manager'))),
    ),
  );
}

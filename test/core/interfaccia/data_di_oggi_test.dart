import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/core/interfaccia/data_di_oggi.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('scrive la data di oggi e la cambia passata la mezzanotte', (
    tester,
  ) async {
    var adesso = DateTime(2026, 12, 31, 23, 59, 30);
    await tester.pumpWidget(
      MaterialApp(home: DataDiOggi(orologio: () => adesso)),
    );

    expect(find.text('Oggi: 31/12/2026'), findsOneWidget);

    adesso = DateTime(2027, 1, 1, 0, 0, 30);
    await tester.pump(DataDiOggi.intervallo);

    expect(find.text('Oggi: 01/01/2027'), findsOneWidget);
  });
}

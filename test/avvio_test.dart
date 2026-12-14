import 'package:flutter_test/flutter_test.dart';
import 'package:fratres_manager/main.dart' as avvio;

void main() {
  testWidgets("l'applicazione si avvia", (tester) async {
    avvio.main();
    await tester.pump();

    expect(find.text('Fratres Manager'), findsOneWidget);
  });
}

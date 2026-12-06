import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cart_buddy/ui/widgets/trip_export_name_dialog.dart';

void main() {
  testWidgets(
    'keeps the filename controller alive through the dialog reverse transition',
    (tester) async {
      String? selectedName;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  selectedName = await showDialog<String>(
                    context: context,
                    builder: (_) =>
                        const TripExportNameDialog(initialName: 'sample trip'),
                  );
                },
                child: const Text('Open export dialog'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open export dialog'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byType(TextField), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'm4.8 acceptance');

      await tester.tap(find.text('Save inside app'));

      // showDialog completes when Navigator.pop is called, but the route and
      // its TextField remain mounted during the reverse transition.
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump();

      expect(selectedName, 'm4.8 acceptance');
      expect(find.byType(TextField), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('cancel closes the export naming dialog without a filename', (
    tester,
  ) async {
    String? selectedName = 'not-set';

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedName = await showDialog<String>(
                  context: context,
                  builder: (_) =>
                      const TripExportNameDialog(initialName: 'sample trip'),
                );
              },
              child: const Text('Open export dialog'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open export dialog'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();

    expect(selectedName, isNull);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

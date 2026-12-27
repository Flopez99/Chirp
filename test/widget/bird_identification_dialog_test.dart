import 'package:chirp/models/bird.dart';
import 'package:chirp/widgets/bird_identification_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> birdJson(int id) => {
  'id': id,
  'name': 'Bird $id',
  'scientificName': 'Genus species$id',
  'speciesCode': 'bird$id',
};

void main() {
  testWidgets(
    'unlisted first suggestion remains visible and cannot be selected',
    (tester) async {
      Bird? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder:
                (context) => Scaffold(
                  body: TextButton(
                    onPressed: () async {
                      selected = await showDialog<Bird>(
                        context: context,
                        builder:
                            (_) => BirdIdentificationDialog(
                              result: {
                                'suggestions': [
                                  {
                                    'name': 'Rare Bird',
                                    'scientificName': 'Rare species',
                                    'rank': 1,
                                    'reason': 'Distinctive face pattern.',
                                    'bird': null,
                                  },
                                  {
                                    'rank': 2,
                                    'reason': 'Wing bars.',
                                    'bird': birdJson(2),
                                  },
                                ],
                                'note': 'The wing is partly obscured.',
                              },
                            ),
                      );
                    },
                    child: const Text('Identify'),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('Identify'));
      await tester.pumpAndSettle();
      expect(find.text('1. Rare Bird'), findsOneWidget);
      expect(find.textContaining('Not in our catalogue'), findsOneWidget);
      expect(find.text('The wing is partly obscured.'), findsOneWidget);
      expect(find.text('High confidence'), findsNothing);
      expect(
        tester.getTopLeft(find.text('1. Rare Bird')).dy,
        lessThan(tester.getTopLeft(find.text('2. Bird 2')).dy),
      );
      await tester.tap(find.byKey(const ValueKey('bird-suggestion-0')));
      await tester.pumpAndSettle();
      expect(selected, isNull);
      expect(find.byType(BirdIdentificationDialog), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const ValueKey('bird-suggestion-1')),
      );
      await tester.tap(find.byKey(const ValueKey('bird-suggestion-1')));
      await tester.pumpAndSettle();
      expect(selected?.id, 2);
      expect(find.byType(BirdIdentificationDialog), findsNothing);
    },
  );

  testWidgets('broad identification shows advice without forcing a species', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: BirdIdentificationDialog(
          result: {
            'suggestions': [],
            'broader_identification': 'Accipitridae',
            'note': 'Cannot distinguish these hawks.',
            'photo_advice': 'Try an underside view.',
          },
        ),
      ),
    );
    expect(find.text('Species uncertain'), findsOneWidget);
    expect(find.text('Broader identification: Accipitridae'), findsOneWidget);
    expect(
      find.text('For a better ID: Try an underside view.'),
      findsOneWidget,
    );
    expect(find.text('Tap to select'), findsNothing);
    expect(find.text('Choose manually / try another photo'), findsOneWidget);
  });

  testWidgets(
    'all five suggestions are retained and legacy backend is supported',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: BirdIdentificationDialog(
            result: {
              'alternatives': [
                for (var id = 1; id <= 5; id++)
                  {
                    'bird': birdJson(id),
                    'score': 150,
                    'reasons': ['Visible wing bars.'],
                  },
              ],
            },
          ),
        ),
      );
      expect(find.text('5. Bird 5'), findsOneWidget);
      expect(find.text('High confidence'), findsNothing);
      expect(find.text('Visible wing bars.'), findsNWidgets(5));
    },
  );
}

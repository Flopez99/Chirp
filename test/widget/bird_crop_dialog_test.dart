import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:chirp/widgets/bird_crop_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'crop selection returns normalized coordinates on a portrait photo',
    (tester) async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(Colors.blue, BlendMode.src);
      final picture = recorder.endRecording();
      final data = await tester.runAsync(() async {
        final image = await picture.toImage(100, 200);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        return data;
      });
      picture.dispose();
      Rect? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              return Scaffold(
                body: TextButton(
                  onPressed: () async {
                    selected = await showDialog<Rect>(
                      context: context,
                      builder:
                          (_) =>
                              BirdCropDialog(image: data!.buffer.asUint8List()),
                    );
                  },
                  child: const Text('Open'),
                ),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.runAsync(() async {
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final area = find.byKey(const ValueKey('bird-crop-area'));
      final bounds = tester.getRect(area);
      expect(bounds.width / bounds.height, closeTo(0.5, 0.01));
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Use selection'),
            )
            .onPressed,
        isNull,
      );
      final start =
          bounds.topLeft + Offset(bounds.width * 0.2, bounds.height * 0.2);
      final gesture = await tester.startGesture(start);
      await gesture.moveTo(
        bounds.topLeft + Offset(bounds.width * 0.8, bounds.height * 0.8),
      );
      await gesture.up();
      await tester.pump();
      await tester.tap(find.text('Use selection'));
      await tester.pumpAndSettle();
      expect(selected, isNotNull);
      expect(selected!.left, closeTo(0.2, 0.02));
      expect(selected!.top, closeTo(0.2, 0.02));
      expect(selected!.right, closeTo(0.8, 0.02));
      expect(selected!.bottom, closeTo(0.8, 0.02));
    },
  );

  testWidgets('bad image can be dismissed without a crop', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: BirdCropDialog(image: Uint8List.fromList([0]))),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pumpAndSettle();
    expect(
      find.text('Could not preview this photo. Try another image.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Use selection'),
          )
          .onPressed,
      isNull,
    );
  });
}

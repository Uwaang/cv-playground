import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_app/features/vision_demo/vision_image_viewer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  testWidgets('full-screen viewer supports zoom, fit reset and back', (tester) async {
    final bytes = Uint8List.fromList(img.encodePng(img.Image(width: 4, height: 4)));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showVisionImageViewer(
                context,
                bytes: bytes,
                title: 'Canny output',
              ),
              child: const Text('Open preview'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open preview'));
    await tester.pumpAndSettle();
    expect(find.text('Canny output'), findsOneWidget);
    final interactive = tester.widget<InteractiveViewer>(
      find.byKey(const Key('vision_image_viewer')),
    );
    expect(interactive.maxScale, 8);
    expect(find.byKey(const Key('vision_viewer_image')), findsOneWidget);
    await tester.tap(find.byKey(const Key('vision_viewer_reset')));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open preview'), findsOneWidget);
    expect(find.byKey(const Key('vision_image_viewer')), findsNothing);
  });
}

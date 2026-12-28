import 'package:flutter/material.dart';
import 'package:flutter_app/features/vision_demo/vision_demo_page.dart';
import 'package:flutter_app/features/vision_demo/vision_model_download.dart';
import 'package:flutter_app/features/vision_demo/vision_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows size, license and source before any download', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VisionModelDownload(
            model: depthAnythingV2Small,
            enabled: true,
            onChanged: (_) => fail('Nothing may be downloaded without a tap.'),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Download model (27 MB)'), findsOneWidget);
    expect(find.textContaining('Apache-2.0'), findsOneWidget);
    expect(find.textContaining('huggingface.co'), findsOneWidget);
  });

  testWidgets('runtime selector reports the chosen runtime', (tester) async {
    VisionRuntime? chosen;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VisionRuntimeSelector(value: VisionRuntime.openCv, onChanged: (value) => chosen = value),
        ),
      ),
    );
    await tester.tap(find.text('ONNX Runtime'));
    expect(chosen, VisionRuntime.onnxRuntime);
  });

  testWidgets('license page is reachable', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: VisionDemoPage()));
    await tester.tap(find.byTooltip('Open-source licenses'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('CV Playground'), findsWidgets);
  });
}

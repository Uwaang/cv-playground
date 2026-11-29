import 'package:flutter_app/features/vision_demo/vision_pixels.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('RGB888 retains distinct red and green pixels', () {
    final image = img.Image(width: 2, height: 1)
      ..setPixelRgb(0, 0, 255, 0, 0)
      ..setPixelRgb(1, 0, 0, 255, 0);
    expect(toRgb888(image), [255, 0, 0, 0, 255, 0]);
  });

  test('fully transparent pixel composites onto white', () {
    final image = img.Image(width: 1, height: 1, numChannels: 4)
      ..setPixelRgba(0, 0, 12, 34, 56, 0);
    expect(toRgb888(image), [255, 255, 255]);
  });
}

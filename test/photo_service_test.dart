import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:book_me/services/photo_service.dart';

void main() {
  Uint8List noisyPng(int width, int height) {
    final random = Random(7);
    final image = img.Image(width: width, height: height);
    for (final pixel in image) {
      pixel
        ..r = random.nextInt(256)
        ..g = random.nextInt(256)
        ..b = random.nextInt(256);
    }
    return Uint8List.fromList(img.encodePng(image));
  }

  test('shrinks a large noisy photo to at most 1280 px and 180 KB', () async {
    final processed = await processPhoto(noisyPng(2400, 1600));
    expect(processed.bytes.length, lessThanOrEqualTo(maxPhotoBytes));
    expect(processed.width, lessThanOrEqualTo(maxPhotoSide));
    expect(processed.height, lessThanOrEqualTo(maxPhotoSide));
    final decoded = img.decodeJpg(processed.bytes)!;
    expect(decoded.width, processed.width);
    expect(decoded.height, processed.height);
  });

  test('keeps the aspect ratio and does not enlarge a small photo', () async {
    final processed = await processPhoto(noisyPng(300, 200));
    expect(processed.width, 300);
    expect(processed.height, 200);
  });

  test('rejects a file that is not an image', () async {
    expect(
      () => processPhoto(Uint8List.fromList([1, 2, 3])),
      throwsA(isA<FormatException>()),
    );
  });
}

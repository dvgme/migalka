import 'dart:ui' show ImageByteFormat, PictureRecorder;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:migalka/app/app.dart';
import 'package:migalka/features/catalog.dart';

Future<List<int>> previewColors(int mode, double phase) async {
  const width = 84, height = 28, pitch = 6;
  final recorder = PictureRecorder();
  final effect = melkCatalog.firstWhere((effect) => effect.id == mode);
  StripPreview(
    effect,
    AlwaysStoppedAnimation(phase),
    false,
  ).paint(Canvas(recorder), Size(width.toDouble(), height.toDouble()));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final pixels = (await image.toByteData(
      format: ImageByteFormat.rawStraightRgba,
    ))!;
    return [
      for (var x = pitch ~/ 2; x < width; x += pitch)
        (pixels.getUint32((height ~/ 2 * width + x) * 4) >> 8),
    ];
  } finally {
    image.dispose();
    picture.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'MELK seven-color water includes white, unlike six-color transition',
    () async {
      expect(await previewColors(39, 0), contains(0xffffff));
      expect(await previewColors(9, 0), isNot(contains(0xffffff)));
    },
  );

  test('MELK running dot moves over a constant background', () async {
    final forward = await previewColors(113, .25);
    final backward = await previewColors(114, .25);

    expect(forward.where((color) => color == 0xff0000), hasLength(1));
    expect(forward.where((color) => color == 0xffffff), hasLength(13));
    expect(forward.indexOf(0xff0000), 3);
    expect(backward.indexOf(0xff0000), 10);
  });

  test('MELK jumps and strobes change the entire strip over time', () async {
    expect((await previewColors(193, .01)).toSet(), {0xff0000});
    expect((await previewColors(193, .17)).toSet(), {0xffff00});
    expect((await previewColors(196, .01)).toSet(), {0xff0000});
    expect((await previewColors(196, .10)).toSet(), {0x000000});
  });
}

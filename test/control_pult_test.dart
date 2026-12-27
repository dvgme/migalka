import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:migalka/app/app.dart';
import 'package:migalka/app/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('pult edits light, saves presets and opens existing routes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final studio = Studio(await SharedPreferences.getInstance())..lang = 'en';
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    router.go('/');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [store.overrideWith((_) => studio)],
        child: const Migalka(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Light preview'), findsOneWidget);

    final brightness = find.byType(Slider).first;
    final sliderRect = tester.getRect(brightness);
    await tester.tapAt(
      Offset(sliderRect.left + sliderRect.width * .4, sliderRect.center.dy),
    );
    await tester.pumpAndSettle();
    expect(studio.scene.level, inInclusiveRange(35, 44));

    final sector = tester.getRect(find.bySemanticsLabel('Color'));
    await tester.tapAt(sector.topCenter + const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(studio.scene.value, isNot(0x39e6c1));

    await tester.tap(find.byTooltip('Amber'));
    await tester.pumpAndSettle();
    expect(studio.scene.value, 0xffa65a);

    await tester.tap(find.text('#FFA65A'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '#1234AB');
    expect(tester.widget<TextFormField>(fields.at(1)).controller!.text, '18');
    expect(tester.widget<TextFormField>(fields.at(3)).controller!.text, '171');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(studio.scene.value, 0x1234ab);

    await tester.tap(find.text('RGB'));
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(2), '85');
    expect(
      tester.widget<TextFormField>(fields.at(0)).controller!.text,
      '1255AB',
    );
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(studio.scene.value, 0x1255ab);

    await tester.tap(find.byTooltip('Favorite'));
    await tester.pumpAndSettle();
    expect(studio.scenes.single.value, 0x1255ab);
    expect(studio.scenes.single.level, studio.scene.level);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/presets');
    expect(find.text('#1255AB'), findsOneWidget);

    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(router.routeInformationProvider.value.uri.path, '/devices');
    expect(tester.takeException(), isNull);

    studio.theme = 'light';
    studio.changed();
    tester.view.physicalSize = const Size(320, 680);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    router.go('/');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byTooltip('#FFFFFF'), 220);
    await tester.pumpAndSettle();
    expect(find.text('White tones'), findsOneWidget);
    await tester.tap(find.byTooltip('#FFFFFF'));
    await tester.pumpAndSettle();
    expect(studio.scene.value, 0xffffff);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

import 'dart:async';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:migalka/app/app.dart';
import 'package:migalka/app/store.dart';
import 'package:migalka/core/ble.dart';
import 'package:migalka/core/protocol.dart';
import 'package:migalka/features/effects.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Characteristic extends BluetoothCharacteristic {
  _Characteristic(Profile profile)
    : super(
        remoteId: DeviceIdentifier(profile.id),
        serviceUuid: Guid(profile.service),
        characteristicUuid: Guid(profile.characteristic),
      );

  @override
  CharacteristicProperties get properties =>
      CharacteristicProperties(write: true, writeWithoutResponse: true);
}

class _LocalLink extends Ble {
  _LocalLink(Profile profile, {this.onSend}) {
    active = profile;
    ports.add(Endpoint(_Characteristic(profile)));
  }

  final Future<void> Function(List<int>)? onSend;

  @override
  Future<void> send(Endpoint e, List<int> b, bool fast) async {
    check(e);
    await onSend?.call(b);
  }
}

Profile _profile(String id, String name) {
  final lamp = BleLamp.byName(name)!;
  return Profile(
    id,
    name,
    advertised: name,
    driver: lamp.driver,
    service: lamp.service,
    characteristic: lamp.characteristic,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'preserves independent strip settings and named group membership',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final studio = Studio(prefs);
      final profiles = [
        for (final (id, name) in [
          ('one', 'MELK-OA00005'),
          ('two', 'MELK-OA10'),
        ])
          _profile(id, name),
      ];
      studio.devices.addAll(profiles);
      for (final p in profiles) {
        studio.links[p.id] = StripLink(_LocalLink(p));
      }

      studio.select([profiles[0]]);
      studio.scene.level = 35;
      studio.change(value: 0xff0000);
      studio.select([profiles[1]]);
      studio.scene.level = 75;
      studio.change(value: 0x0000ff);
      studio.select([profiles[0]]);
      expect((studio.scene.value, studio.scene.level), (0xff0000, 35));

      studio.select(profiles);
      studio.saveGroup('Room');
      studio.renameGroup('Room', 'Living room');
      studio.select([profiles[1]]);
      expect(await studio.openGroup('Living room'), isTrue);
      expect(studio.targets.map((p) => p.id), ['one', 'two']);
      studio.togglePower();
      studio.dispose();

      final restored = Studio(prefs);
      expect(restored.groups, {
        'Living room': {'one', 'two'},
      });
      expect(restored.devices.map((p) => (p.lastColor, p.lastLevel)), [
        (0xff0000, 35),
        (0x0000ff, 75),
      ]);
      await restored.forget(restored.devices.first);
      expect(restored.groups, isEmpty);
      restored.dispose();
    },
  );

  test(
    'sends equivalent native modes to mixed controllers one at a time',
    () async {
      SharedPreferences.setMockInitialValues({});
      final studio = Studio(await SharedPreferences.getInstance());
      addTearDown(studio.dispose);
      final melk = _profile('one', 'MELK-OA00005');
      final dmx = _profile('two', 'LEDDMX-03-3408');
      final started = Completer<void>(), release = Completer<void>();
      final modes = <(Profile, List<int>)>[];
      for (final p in [melk, dmx]) {
        studio.links[p.id] = StripLink(
          _LocalLink(
            p,
            onSend: (packet) async {
              if (packet[2] != 3) return;
              modes.add((p, packet));
              if (modes.length == 1) {
                started.complete();
                await release.future;
              }
            },
          ),
        );
      }
      studio.select([melk, dmx]);
      expect(studio.mixedModeCatalogs, isTrue);
      expect(studio.stripModes.map((mode) => mode.id), contains(113));
      expect(studio.stripModes.map((mode) => mode.id), isNot(contains(3)));

      final unsupported = Scene(
        'Magic or transition',
        0,
        hardware: 3,
        melk: true,
      );
      expect(studio.canPlayStripMode(unsupported), isFalse);
      studio.change(preset: unsupported);
      expect(studio.scene.hardware, isNull);

      studio.change(value: 0xff0000);
      await Future.wait(studio.links.values.map((link) => link.queue.idle));
      final preset = Scene('Running dot', 0, hardware: 113, melk: true);
      expect(studio.canPlayStripMode(preset), isTrue);
      studio.change(preset: preset);
      try {
        await started.future.timeout(const Duration(seconds: 2));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        expect(modes, hasLength(1));
      } finally {
        release.complete();
      }
      await Future.wait(studio.links.values.map((link) => link.queue.idle));

      expect(modes, hasLength(2));
      expect(
        Map.fromEntries(modes.map((entry) => MapEntry(entry.$1, entry.$2))),
        {
          melk: [126, 7, 3, 113, 255, 255, 255, 0, 239],
          dmx: [123, 255, 3, 131, 255, 255, 255, 255, 191],
        },
      );
    },
  );

  test('compatible MELK models keep their full catalog in a group', () async {
    SharedPreferences.setMockInitialValues({});
    final studio = Studio(await SharedPreferences.getInstance());
    addTearDown(studio.dispose);
    final received = <List<int>>[];
    final profiles = [
      _profile('one', 'MELK-OA00005'),
      _profile('two', 'MELK-OC21'),
    ];
    for (final p in profiles) {
      studio.links[p.id] = StripLink(
        _LocalLink(
          p,
          onSend: (packet) async {
            if (packet[2] == 3) received.add(packet);
          },
        ),
      );
    }
    studio.select(profiles);

    expect(studio.mixed, isTrue);
    expect(studio.mixedModeCatalogs, isFalse);
    expect(studio.stripModes, hasLength(213));
    studio.change(preset: Scene('Transition', 0, hardware: 3, melk: true));
    await Future.wait(studio.links.values.map((link) => link.queue.idle));
    expect(
      received,
      unorderedEquals([
        [126, 7, 3, 3, 255, 255, 255, 0, 239],
        [126, 5, 3, 3, 6, 255, 255, 0, 239],
      ]),
    );

    final rgbOnly = _profile('three', 'ELK-BLEDOM');
    studio.links[rgbOnly.id] = StripLink(_LocalLink(rgbOnly));
    studio.select([...profiles, rgbOnly]);
    expect(studio.canControl, isTrue);
    expect(studio.supportsModes, isFalse);
  });

  test(
    'group brightness scales each connected strip and persists its trim',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final studio = Studio(prefs);
      addTearDown(studio.dispose);
      final first = _profile('one', 'MELK-OA00005');
      final second = _profile('two', 'MELK-OA10');
      final writes = <List<Object>>[];
      studio.devices.addAll([first, second]);
      for (final p in [first, second]) {
        studio.links[p.id] = StripLink(
          _LocalLink(
            p,
            onSend: (packet) async {
              writes.add([p, packet]);
            },
          ),
        );
      }
      Future<void> idle() =>
          Future.wait(studio.links.values.map((link) => link.queue.idle));

      studio.select([first, second]);
      studio.scene.level = 60;
      studio.change();
      await idle();
      writes.clear();

      studio.setGroupBrightness(first, 50);
      await idle();
      expect(studio.scene.level, 60);
      expect(writes, [
        [first, (protocol(first) as BuiltInEffects).modeLevel(30)],
      ]);
      studio.setGroupBrightness(second, 150);
      await idle();
      expect(second.groupBrightness, 100);
      expect(studio.outputBrightness(second), 60);

      writes.clear();
      studio.scene.level = 80;
      studio.change();
      await idle();
      expect(
        writes,
        unorderedEquals([
          [first, (protocol(first) as BuiltInEffects).modeLevel(40)],
          [second, (protocol(second) as BuiltInEffects).modeLevel(80)],
        ]),
      );

      writes.clear();
      studio.setGroupBrightness(first, 0);
      await idle();
      expect(writes, [
        [first, (protocol(first) as BuiltInEffects).power(false)],
      ]);
      expect(studio.power, isTrue);
      studio.save();
      final restored = Studio(prefs);
      addTearDown(restored.dispose);
      expect(restored.devices.map((p) => p.groupBrightness), [0, 100]);

      studio.select([first]);
      expect(studio.outputBrightness(first), 80);
      final legacy = first.toJson()..remove('groupBrightness');
      expect(Profile.from(legacy).groupBrightness, 100);
      legacy['groupBrightness'] = 150;
      expect(Profile.from(legacy).groupBrightness, 100);
      legacy['groupBrightness'] = -5;
      expect(Profile.from(legacy).groupBrightness, 0);
    },
  );

  testWidgets(
    'a full-width strip list expands and responds to a single held gesture',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final studio = Studio(await SharedPreferences.getInstance())..lang = 'en';
      final first = _profile('one', 'MELK-OA00005');
      final second = _profile('two', 'MELK-OA10');
      for (final p in [first, second]) {
        studio.links[p.id] = StripLink(_LocalLink(p));
      }
      studio.select([first, second]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [store.overrideWith((_) => studio)],
          child: const Migalka(),
        ),
      );
      await tester.pumpAndSettle();

      final group = find.text('Selected strips · 2');
      final list = find.byKey(const ValueKey('strip-brightness-list'));
      final tile = find.ancestor(of: group, matching: find.byType(InkWell));
      final tileBounds = tester.getRect(tile);
      final origin = tester.getCenter(group);
      bool isSelected(Profile strip) {
        final row = find.descendant(
          of: list,
          matching: find.byKey(ValueKey(strip.id)),
        );
        final semantics = find.descendant(
          of: row,
          matching: find.byType(Semantics),
        );
        return tester.widget<Semantics>(semantics.first).properties.selected ==
            true;
      }

      final gesture = await tester.startGesture(origin);
      await tester.pump(kLongPressTimeout);
      expect(list, findsOneWidget);
      final listBounds = tester.getRect(list);
      expect(listBounds.left, tileBounds.left);
      expect(listBounds.width, tileBounds.width);
      expect(listBounds.top, tileBounds.bottom);
      expect(
        find.descendant(of: list, matching: find.text(first.name)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: list, matching: find.text(second.name)),
        findsOneWidget,
      );
      expect(isSelected(first), isTrue);
      expect(isSelected(second), isFalse);

      await gesture.moveBy(const Offset(-60, 0));
      await tester.pump();
      expect(first.groupBrightness, 70);
      expect(second.groupBrightness, 100);

      await gesture.moveBy(const Offset(0, -55));
      await tester.pump();
      expect(isSelected(first), isFalse);
      expect(isSelected(second), isTrue);
      expect(second.groupBrightness, 100);

      await gesture.moveBy(const Offset(-260, 0));
      await tester.pump();
      expect(second.groupBrightness, 0);
      expect(first.groupBrightness, 70);

      await gesture.moveBy(const Offset(280, 0));
      await tester.pump();
      expect(second.groupBrightness, 100);
      expect(first.groupBrightness, 70);

      await gesture.moveBy(const Offset(180, 0));
      await tester.pump();
      expect(tester.getRect(list), listBounds);
      expect(second.groupBrightness, 100);

      await gesture.moveBy(const Offset(0, 52));
      await tester.pump();
      expect(isSelected(first), isTrue);
      expect(isSelected(second), isFalse);
      await gesture.up();
      await tester.pump();
      expect(list, findsNothing);
      expect(router.routeInformationProvider.value.uri.path, '/');

      final cancelled = await tester.startGesture(origin);
      await tester.pump(kLongPressTimeout);
      expect(list, findsOneWidget);
      await cancelled.cancel();
      await tester.pump();
      expect(list, findsNothing);

      expect(find.text('ON'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Turn off'));
      await tester.pumpAndSettle();
      expect(studio.power, isFalse);
      await tester.tap(find.bySemanticsLabel('Turn on'));
      await tester.pumpAndSettle();
      expect(studio.power, isTrue);

      await tester.tap(group);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/devices');
      router.go('/');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}

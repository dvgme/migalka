import 'package:flutter_test/flutter_test.dart';
import 'package:migalka/core/protocol.dart';

Profile profileFor(String name) {
  final lamp = BleLamp.byName(name)!;
  return Profile(
    'test-strip',
    name,
    advertised: name,
    driver: lamp.driver,
    service: lamp.service,
    characteristic: lamp.characteristic,
  );
}

void main() {
  for (final name in ['MELK-OA00005', 'MELK-OA10   5F']) {
    test('$name uses Lotus packets for built-in animations', () {
      final profile = Profile.from(profileFor(name).toJson());
      final driver = protocol(profile) as BuiltInEffects;

      expect(driver.matches(profile), isTrue);
      expect(driver.withoutResponse, isTrue);
      expect(driver.usesMelkModes, isTrue);
      expect(driver, isNot(isA<EffectProtocol>()));
      expect(driver.effect(0), [126, 7, 3, 0, 255, 255, 255, 0, 239]);
      expect(driver.effect(143), [126, 7, 3, 143, 255, 255, 255, 0, 239]);
      expect(() => driver.effect(213), throwsRangeError);
      expect(driver.speed(45), [126, 4, 2, 45, 255, 255, 255, 0, 239]);
    });
  }

  test('OC21 and LEDDMX keep their own effect packets', () {
    final oc21 = protocol(profileFor('MELK-OC21')) as EffectProtocol;
    final dmx = protocol(profileFor('LEDDMX-03-3408')) as EffectProtocol;

    expect(oc21.effect(143), [126, 5, 3, 143, 6, 255, 255, 0, 239]);
    expect(dmx.effect(143), [123, 255, 3, 143, 255, 255, 255, 255, 191]);
    expect(protocol(profileFor('ELK-BLEDOM')), isNot(isA<BuiltInEffects>()));
  });

  test('OA00 switches and configures the controller microphone', () {
    final driver = protocol(profileFor('MELK-OA00005')) as SwitchableMicrophone;

    expect(driver.musicModes, 8);
    expect(driver.microphone(true), [126, 4, 7, 1, 255, 255, 255, 0, 239]);
    expect(driver.microphone(false), [126, 4, 7, 0, 255, 255, 255, 0, 239]);
    expect(driver.sound(1), [126, 5, 3, 129, 4, 255, 255, 0, 239]);
    expect(driver.sound(7), [126, 5, 3, 135, 4, 255, 255, 0, 239]);
    expect(driver.sensitivity(75), [126, 4, 6, 75, 255, 255, 255, 0, 239]);
  });

  test('Lotus timers translate weekdays and clear unused power slots', () {
    final driver = protocol(profileFor('MELK-OA00005')) as ControllerSchedule;
    final sunday = DateTime(2026, 12, 27, 21, 10, 5);
    expect(driver.alarmLimit, 2);
    expect(driver.separatePowerTimers, isTrue);
    expect(driver.schedule(sunday, [StripAlarm(true, 450, 3)]), [
      [126, 6, 131, 21, 10, 5, 7, 0, 239],
      [126, 7, 130, 7, 30, 0, 0, 193, 239],
      [126, 7, 130, 0, 0, 0, 1, 0, 239],
    ]);
    expect(driver.schedule(sunday, [StripAlarm(false, 1380, 127)]).last, [
      126,
      7,
      130,
      23,
      0,
      0,
      1,
      255,
      239,
    ]);
    expect(driver.schedule(sunday, []), [
      [126, 7, 130, 0, 0, 0, 0, 0, 239],
      [126, 7, 130, 0, 0, 0, 1, 0, 239],
    ]);
    expect(
      () => driver.schedule(sunday, [
        StripAlarm(true, 60, 1),
        StripAlarm(true, 120, 2),
      ]),
      throwsArgumentError,
    );
  });
}

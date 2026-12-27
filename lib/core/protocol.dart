import 'dart:ui';

typedef Json = Map<String, dynamic>;
int withChannel(int current, int index, int channel) {
  RangeError.checkValueInInterval(index, 0, 2);
  RangeError.checkValueInInterval(channel, 0, 255);
  final shift = 16 - index * 8;
  return ((current & 0xffffff) & ~(255 << shift)) | (channel << shift);
}

int rgb(Color c) => c.toARGB32() & 0xffffff;
Color color(int n) => Color(0xff000000 | n);
List<int> channels(
  int n,
  String order,
  int brightness, [
  Map<String, int>? gain,
]) {
  RangeError.checkValueInInterval(brightness, 0, 100);
  if (!orders.contains(order)) throw ArgumentError(order);
  return order
      .split('')
      .map(
        (s) =>
            (((n >> (8 * 'BGR'.indexOf(s))) & 255) *
                    brightness *
                    (gain?[s] ?? 100) /
                    10000)
                .round(),
      )
      .toList();
}

const orders = ['RGB', 'RBG', 'GBR', 'GRB', 'BGR', 'BRG'];

class Profile {
  String id, name, order, driver, service, characteristic;
  String advertised;
  bool auto;
  int? _minimum;
  int maximum;
  static const maxGroupBrightness = 100;
  int _groupBrightness;
  int get groupBrightness => _groupBrightness;
  set groupBrightness(int value) =>
      _groupBrightness = value.clamp(0, maxGroupBrightness);
  int get minimum =>
      _minimum ?? (driver == 'LED DMX' || driver == 'LED DMX RGB' ? 5 : 1);
  set minimum(int value) => _minimum = value;
  int brightness(num percent) => percent <= 0
      ? 0
      : (percent * maximum / 100).round().clamp(minimum, maximum);

  int? pixels, appliedPixels;
  int? lastColor, lastLevel;
  String stripOrder, appliedOrder;
  final Map<String, int> gain;
  Profile(
    this.id,
    this.name, {
    this.advertised = '',
    this.order = 'RGB',
    this.driver = 'LED DMX',
    this.service = '',
    this.characteristic = '',
    this.auto = false,
    this.maximum = 100,
    int groupBrightness = maxGroupBrightness,
    this._minimum,
    this.pixels,
    this.appliedPixels,
    this.lastColor,
    this.lastLevel,
    this.stripOrder = 'GRB',
    this.appliedOrder = '',
    Map<String, int>? gain,
  }) : _groupBrightness = groupBrightness.clamp(0, maxGroupBrightness),
       gain = gain ?? {'R': 100, 'G': 100, 'B': 100};
  Profile.from(Json j)
    : this(
        j['id'],
        j['name'],
        order: j['order'],
        driver: j['driver'],
        service: j['service'],
        characteristic: j['characteristic'],
        auto: j['auto'],
        minimum: j['minimum'],
        maximum: j['maximum'] ?? 100,
        groupBrightness: j['groupBrightness'] as int? ?? maxGroupBrightness,
        pixels: j['pixels'],
        appliedPixels: j['appliedPixels'],
        lastColor: j['lastColor'],
        lastLevel: j['lastLevel'],
        stripOrder: j['stripOrder'] ?? 'GRB',
        appliedOrder: j['appliedOrder'] ?? '',
        gain: j['gain'] == null ? null : Map<String, int>.from(j['gain']),
        advertised: j['advertised'] ?? j['name'],
      );
  Json toJson() => {
    'id': id,
    'advertised': advertised,
    'name': name,
    'order': order,
    'driver': driver,
    'service': service,
    'characteristic': characteristic,
    'auto': auto,
    'minimum': _minimum,
    'maximum': maximum,
    'groupBrightness': groupBrightness,
    'pixels': pixels,
    'appliedPixels': appliedPixels,
    'lastColor': lastColor,
    'lastLevel': lastLevel,
    'stripOrder': stripOrder,
    'appliedOrder': appliedOrder,
    'gain': gain,
  };
}

abstract interface class LedControllerProtocol {
  List<int> encode(int value, int level);
}

/// Only verified implementations may opt into automatic writes.
abstract interface class VerifiedBleProtocol implements LedControllerProtocol {
  bool matches(Profile profile);
  bool get withoutResponse;
  List<int> power(bool on);
}

abstract interface class BuiltInEffects implements VerifiedBleProtocol {
  bool get usesMelkModes;
  List<int> modeLevel(int level);
  List<int> speed(int percent);
  List<int> effect(int id);
}

abstract interface class ControllerMusic implements VerifiedBleProtocol {
  int get musicModes;
  List<int> sound(int style);
  List<int> sensitivity(int value);
}

abstract interface class SwitchableMicrophone implements ControllerMusic {
  List<int> microphone(bool on);
}

abstract interface class ControllerSchedule implements VerifiedBleProtocol {
  int get alarmLimit;
  bool get separatePowerTimers;
  List<List<int>> schedule(DateTime now, List<StripAlarm> alarms);
}

abstract interface class EffectProtocol
    implements BuiltInEffects, ControllerMusic {
  List<int> configureStrip(int pixels, String order);
}

abstract interface class HardwareBrightness implements VerifiedBleProtocol {
  List<int> modeLevel(int level);
}

// duoCo StripX MELK-OC21. FFF3 is a write-without-response endpoint.
// Color and global brightness are separate registers.
class MelkProtocol
    implements EffectProtocol, HardwareBrightness, SwitchableMicrophone {
  final Profile profile;
  MelkProtocol(this.profile);
  @override
  bool matches(Profile p) => BleLamp.melk.matches(p);
  @override
  bool get withoutResponse => true;
  @override
  bool get usesMelkModes => true;
  @override
  int get musicModes => 8;
  @override
  List<int> power(bool on) => [
    126,
    4,
    4,
    on ? 1 : 0,
    0,
    on ? 1 : 0,
    255,
    0,
    239,
  ];
  @override
  List<int> encode(int value, int level) => [
    126,
    7,
    5,
    3,
    ...channels(value, profile.order, 100, profile.gain),
    16,
    239,
  ];
  @override
  List<int> modeLevel(int level) => [
    126,
    4,
    1,
    RangeError.checkValueInInterval(level, 0, 100),
    0,
    255,
    255,
    0,
    239,
  ];
  @override
  List<int> speed(int percent) => [
    126,
    4,
    2,
    RangeError.checkValueInInterval(percent, 0, 100),
    255,
    255,
    255,
    0,
    239,
  ];
  @override
  List<int> effect(int id) => [
    126,
    5,
    3,
    RangeError.checkValueInInterval(id, 0, 212),
    6,
    255,
    255,
    0,
    239,
  ];
  @override
  List<int> microphone(bool on) => [
    126,
    4,
    7,
    on ? 1 : 0,
    255,
    255,
    255,
    0,
    239,
  ];
  @override
  List<int> sound(int style) => [
    126,
    7,
    3,
    128 + RangeError.checkValueInInterval(style, 0, musicModes - 1),
    4,
    255,
    255,
    0,
    239,
  ];
  @override
  List<int> sensitivity(int value) => [
    126,
    4,
    6,
    RangeError.checkValueInInterval(value, 0, 100),
    255,
    255,
    255,
    0,
    239,
  ];
  @override
  List<int> configureStrip(int pixels, String order) {
    RangeError.checkValueInInterval(pixels, 1, 1024);
    return [126, 7, 33, pixels & 255, pixels >> 8, 0, 255, 0, 239];
  }
}

class LedDmxProtocol implements LedControllerProtocol {
  final Profile profile;
  LedDmxProtocol(this.profile);
  @override
  List<int> encode(int value, int level) =>
      throw UnsupportedError('Unverified LED DMX');
}

// LED LAMP dialect B, section 4 of LycheeAPPF/led-ble-car PROTOCOL.md.
class LedDmx03 extends LedDmxProtocol
    implements EffectProtocol, ControllerSchedule {
  LedDmx03(super.profile);
  @override
  bool matches(Profile p) => BleLamp.dmx03.matches(p);
  @override
  bool get withoutResponse => false;
  @override
  bool get usesMelkModes => false;
  @override
  int get musicModes => 4;
  @override
  int get alarmLimit => 15;
  @override
  bool get separatePowerTimers => false;
  @override
  List<int> power(bool on) => [
    0x7b,
    255,
    4,
    on ? 1 : 0,
    255,
    255,
    255,
    255,
    0xbf,
  ];
  // LED LAMP 4.3.7 uses selector 0 on the hardware mode screen.
  // LED LAMP 4.3.7, ChipSelectActivity and NetConnectBle.setConfigSPI.
  // Hardware order is independent of the app-side correction in profile.order.
  static const stripOrders = ['RGB', 'RBG', 'GRB', 'GBR', 'BRG', 'BGR'];
  @override
  List<int> configureStrip(int pixels, String order) {
    RangeError.checkValueInInterval(pixels, 1, 1024);
    final sort = stripOrders.indexOf(order) + 1;
    if (sort == 0) throw ArgumentError.value(order);
    return [0x7b, 255, 5, 4, pixels >> 8, pixels & 255, sort, 255, 0xbf];
  }

  @override
  List<int> modeLevel(int level) {
    RangeError.checkValueInInterval(level, 0, 100);
    return [123, 255, 1, level * 32 ~/ 100, level, 0, 255, 255, 191];
  }

  List<int> direction(bool reverse) => [
    123,
    255,
    13,
    reverse ? 1 : 0,
    255,
    255,
    255,
    255,
    191,
  ];
  @override
  List<int> sensitivity(int value) {
    RangeError.checkValueInInterval(value, 0, 100);
    return [123, 255, 12, value, 0, 255, 255, 255, 191];
  }

  @override
  List<int> sound(int style) {
    RangeError.checkValueInInterval(style, 0, musicModes - 1);
    // LEDDMX-03 uses the displayed numbers 1–4. UI indices start at zero.
    return [123, 255, 11, style + 1, 0, 255, 255, 255, 191];
  }

  @override
  List<List<int>> schedule(DateTime now, List<StripAlarm> alarms) {
    if (alarms.isEmpty) {
      return [
        [139, 255, 255, 255, 255, 255, 255, 255, 191],
      ];
    }
    RangeError.checkValueInInterval(alarms.length, 1, alarmLimit);
    return [
      for (final (index, alarm) in alarms.indexed)
        [
          139,
          (now.weekday << 4) | index,
          alarm.on ? 254 : 0,
          alarm.days,
          alarm.minutes ~/ 60,
          alarm.minutes % 60,
          now.hour,
          now.minute,
          191,
        ],
      [
        123,
        255,
        16,
        now.weekday,
        alarms.length,
        255,
        now.hour,
        now.minute,
        191,
      ],
    ];
  }

  @override
  List<int> effect(int id) {
    if (id != 255) RangeError.checkValueInInterval(id, 1, 210);
    return [0x7b, 255, 3, id, 255, 255, 255, 255, 0xbf];
  }

  @override
  List<int> speed(int percent) {
    RangeError.checkValueInInterval(percent, 0, 100);
    return [0x7b, 255, 2, percent, 255, 0, 255, 255, 0xbf];
  }

  @override
  List<int> encode(int value, int level) => [
    0x7b,
    255,
    7,
    ...channels(value, profile.order, level, profile.gain),
    0,
    255,
    0xbf,
  ];
}

class GenericRgbProtocol extends LedDmxProtocol {
  GenericRgbProtocol(super.profile);
  @override
  List<int> encode(int value, int level) =>
      throw UnsupportedError('Unverified RGB');
}

enum BleLamp {
  dmx03('LED DMX', 'ffe0', 'ffe1', r'^LEDDMX-03-[0-9a-f]{4}$'),
  melk('MELK', 'fff0', 'fff3', r'^MELK-OC21(?:\s+\d+)?$'),
  ledBle(
    'LED BLE',
    'ffe0',
    'ffe1',
    r'^(?:LEDBLE-0[0-3]|LEDCAR-00)-[0-9a-f]{4,12}$',
  ),
  ledDmx('LED DMX RGB', 'ffe0', 'ffe1', r'^LEDDMX-0[0-2456]-[0-9a-f]{4,12}$'),
  lotusRgb(
    'Lotus RGB',
    'fff0',
    'fff3',
    r'^(?:ELK[-~]BLEDO(?:M[AB]?|B)?|LED LIGHT STRIP)(?:[ -]+[0-9a-f]+)?$',
  ),
  lotusOa10(
    'Lotus MELK-OA10',
    'fff0',
    'fff3',
    r'^MELK-OA10(?:[ -]+[0-9a-f]+)?$',
  ),
  lotusOa00('Lotus MELK-OA00', 'fff0', 'fff3', r'^MELK-OA00[0-9]{3}$');

  const BleLamp(this.driver, this.service, this.characteristic, this.pattern);
  final String driver, service, characteristic, pattern;

  bool recognizes(String name) =>
      RegExp(pattern, caseSensitive: false).hasMatch(name.trim());

  static BleLamp? byName(String name) =>
      values.where((lamp) => lamp.recognizes(name)).firstOrNull;

  bool matches(Profile p) =>
      p.driver == driver &&
      recognizes(p.advertised) &&
      p.service.toLowerCase() == service &&
      p.characteristic.toLowerCase() == characteristic;

  VerifiedBleProtocol create(Profile p) => switch (this) {
    dmx03 => LedDmx03(p),
    melk => MelkProtocol(p),
    ledBle => LedBleRgb(p),
    ledDmx => LedDmxRgb(p),
    lotusRgb => LotusRgb(p, this),
    lotusOa10 => LotusMelkEffects(p, this),
    lotusOa00 => LotusOa00(p),
  };
}

abstract class RgbLampProtocol implements HardwareBrightness {
  final Profile profile;
  final BleLamp lamp;
  RgbLampProtocol(this.profile, this.lamp);

  @override
  bool matches(Profile p) => lamp.matches(p);
  @override
  bool get withoutResponse => false;

  List<int> rgbChannels(int value) =>
      channels(value, profile.order, 100, profile.gain);
}

// LED LAMP uses two layouts for analog RGB and RGBW controllers.
class LedBleRgb extends RgbLampProtocol {
  LedBleRgb(Profile p) : super(p, BleLamp.ledBle);
  String get model => profile.advertised.trim().toUpperCase();
  bool get shifted => model.startsWith('LEDBLE-03-');

  @override
  List<int> power(bool on) => [
    0x7e,
    if (!shifted) 0xff,
    0x04,
    on ? 1 : 0,
    0xff,
    0xff,
    0xff,
    0xff,
    if (shifted) 0xff,
    0xef,
  ];

  @override
  List<int> encode(int value, int level) => shifted
      ? [0x7e, 0x05, ...rgbChannels(value), 0, 0xff, 0xff, 0xef]
      : [
          0x7e,
          0xff,
          0x05,
          0x03,
          ...rgbChannels(value),
          model.startsWith('LEDBLE-02-') ? 0 : 0xff,
          0xef,
        ];

  @override
  List<int> modeLevel(int level) => [
    0x7e,
    if (!shifted) 0xff,
    0x01,
    RangeError.checkValueInInterval(level, 0, 100),
    0,
    0xff,
    0xff,
    0xff,
    if (shifted) 0xff,
    0xef,
  ];
}

// RGB controls from the LED LAMP palette. Models 02 and 04–06 shift the opcode.
class LedDmxRgb extends RgbLampProtocol {
  LedDmxRgb(Profile p) : super(p, BleLamp.ledDmx);
  bool get shifted => RegExp(
    r'^LEDDMX-0[2456]-',
    caseSensitive: false,
  ).hasMatch(profile.advertised.trim());

  @override
  List<int> power(bool on) => [
    0x7b,
    if (!shifted) 0xff,
    0x04,
    on ? 1 : 0,
    0xff,
    0xff,
    0xff,
    0xff,
    if (shifted) 0xff,
    0xbf,
  ];

  @override
  List<int> encode(int value, int level) => shifted
      ? [0x7b, 0x07, ...rgbChannels(value), 0, 0xff, 0xff, 0xbf]
      : [0x7b, 0xff, 0x07, ...rgbChannels(value), 0, 0xff, 0xbf];

  @override
  List<int> modeLevel(int level) {
    RangeError.checkValueInInterval(level, 0, 100);
    return shifted
        ? [0x7b, 0x01, level, 0, 0xff, 0xff, 0xff, 0xff, 0xbf]
        : [0x7b, 0xff, 0x01, level * 32 ~/ 100, level, 0, 0xff, 0xff, 0xbf];
  }
}

class LotusRgb extends RgbLampProtocol {
  LotusRgb(super.profile, super.lamp);
  bool get _melkOa => lamp == BleLamp.lotusOa10 || lamp == BleLamp.lotusOa00;

  @override
  bool get withoutResponse => _melkOa;

  @override
  List<int> power(bool on) => [
    0x7e,
    0x07,
    0x04,
    on ? 0xff : 0,
    _melkOa ? 0 : 1,
    on ? 1 : 0,
    2,
    1,
    0xef,
  ];

  @override
  List<int> encode(int value, int level) => [
    0x7e,
    0x07,
    0x05,
    0x03,
    ...rgbChannels(value),
    0x10,
    0xef,
  ];

  @override
  List<int> modeLevel(int level) {
    RangeError.checkValueInInterval(level, 0, 100);
    return _melkOa
        ? [0x7e, 0x07, 0x01, level, 0xff, 0xff, 0xff, 0, 0xef]
        : [0x7e, 0x04, 0x01, level, 1, 0xff, 2, 1, 0xef];
  }
}

class LotusMelkEffects extends LotusRgb
    implements BuiltInEffects, ControllerSchedule {
  LotusMelkEffects(super.profile, super.lamp);

  @override
  bool get usesMelkModes => true;
  @override
  int get alarmLimit => 2;
  @override
  bool get separatePowerTimers => true;

  @override
  List<int> effect(int id) => [
    0x7e,
    0x07,
    0x03,
    RangeError.checkValueInInterval(id, 0, 212),
    0xff,
    0xff,
    0xff,
    0,
    0xef,
  ];

  @override
  List<int> speed(int percent) => [
    0x7e,
    0x04,
    0x02,
    RangeError.checkValueInInterval(percent, 0, 100),
    0xff,
    0xff,
    0xff,
    0,
    0xef,
  ];

  @override
  List<List<int>> schedule(DateTime now, List<StripAlarm> alarms) {
    RangeError.checkValueInInterval(alarms.length, 0, alarmLimit);
    if (alarms.length == 2 && alarms.first.on == alarms.last.on) {
      throw ArgumentError.value(alarms, 'alarms', 'One timer per power state');
    }
    return [
      if (alarms.isNotEmpty)
        [
          0x7e,
          0x06,
          0x83,
          now.hour,
          now.minute,
          now.second,
          now.weekday,
          0,
          0xef,
        ],
      _timer(true, alarms.where((alarm) => alarm.on).firstOrNull),
      _timer(false, alarms.where((alarm) => !alarm.on).firstOrNull),
    ];
  }

  List<int> _timer(bool on, StripAlarm? alarm) {
    final minutes = alarm?.minutes ?? 0;
    final days = alarm?.days ?? 0;
    // The app stores Sunday in bit 0. Lotus stores it in bit 6.
    final mask = (days >> 1) | ((days & 1) << 6);
    return [
      0x7e,
      0x07,
      0x82,
      minutes ~/ 60,
      minutes % 60,
      0,
      on ? 0 : 1,
      alarm == null ? 0 : 0x80 | mask,
      0xef,
    ];
  }
}

class LotusOa00 extends LotusMelkEffects implements SwitchableMicrophone {
  LotusOa00(Profile profile) : super(profile, BleLamp.lotusOa00);

  @override
  int get musicModes => 8;

  @override
  List<int> microphone(bool on) => [
    0x7e,
    0x04,
    0x07,
    on ? 1 : 0,
    0xff,
    0xff,
    0xff,
    0,
    0xef,
  ];

  @override
  List<int> sound(int style) => [
    0x7e,
    0x05,
    0x03,
    0x80 + RangeError.checkValueInInterval(style, 0, musicModes - 1),
    0x04,
    0xff,
    0xff,
    0,
    0xef,
  ];

  @override
  List<int> sensitivity(int value) => [
    0x7e,
    0x04,
    0x06,
    RangeError.checkValueInInterval(value, 0, 100),
    0xff,
    0xff,
    0xff,
    0,
    0xef,
  ];
}

LedControllerProtocol protocol(Profile p) {
  final lamp = BleLamp.byName(p.advertised);
  if (lamp != null && lamp.driver == p.driver) return lamp.create(p);
  return p.driver == 'Generic RGB' ? GenericRgbProtocol(p) : LedDmxProtocol(p);
}

class StripAlarm {
  final bool on;
  final int minutes, days;
  StripAlarm(this.on, this.minutes, this.days) {
    RangeError.checkValueInInterval(minutes, 0, 1439);
    RangeError.checkValueInInterval(days, 1, 127);
  }
  StripAlarm.from(Json j) : this(j['on'], j['minutes'], j['days']);
  Json toJson() => {'on': on, 'minutes': minutes, 'days': days};
}

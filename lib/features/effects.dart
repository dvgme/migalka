import 'dart:math';

import 'package:flutter/material.dart';

import '../core/protocol.dart';

enum Mode { solid, fade, rainbow, breathe, pulse, steps, blink, random, custom }

class Scene {
  String name;
  int value, level, speed;
  Mode mode;
  int? hardware;
  bool? reverse;
  bool star, melk;
  List<int> palette;
  Scene(
    this.name,
    this.value, {
    this.hardware,
    this.melk = false,
    this.reverse,
    this.level = 80,
    this.speed = 45,
    this.mode = Mode.solid,
    this.star = false,
    List<int>? colors,
  }) : palette = colors ?? [value, 0xff427a, 0xffae46];
  Scene.from(Json j)
    : this(
        j['name'],
        (j['value'] as int) & 0xffffff,
        hardware: j['hardware'],
        melk: j['melk'] ?? false,
        reverse: j['reverse'],
        level: j['level'],
        speed: j['speed'],
        mode: Mode.values.byName(j['mode']),
        star: j['star'],
        colors: List<int>.from(j['palette']),
      );
  Json toJson() => {
    'name': name,
    'hardware': hardware,
    'melk': melk,
    'reverse': reverse,
    'value': value,
    'level': level,
    'speed': speed,
    'mode': mode.name,
    'star': star,
    'palette': palette,
  };
}

final builtins =
    <String, int>{
          'Emerald': 0x00ed97,
          'Ocean': 0x008aff,
          'Sunset': 0xff6237,
          'Neon': 0xd22fff,
          'Ice': 0x9fefff,
          'Warm White': 0xffd49a,
          'Cyberpunk': 0xff007e,
          'Night': 0x4334ac,
        }.entries
        .map((e) => Scene(e.key, e.value, level: e.key == 'Night' ? 15 : 80))
        .toList();

class EffectEngine {
  int frame(Scene s, double seconds) {
    final t = seconds * (.15 + s.speed * .0135),
        f = t % 1,
        p = s.palette,
        i = t.floor() % p.length;
    int dim(double a) => rgb(Color.lerp(Colors.black, color(s.value), a)!);
    return switch (s.mode) {
      Mode.solid => s.value,
      Mode.fade => rgb(
        Color.lerp(color(p[i]), color(p[(i + 1) % p.length]), f)!,
      ),
      Mode.rainbow => rgb(HSVColor.fromAHSV(1, t * 60 % 360, 1, 1).toColor()),
      Mode.breathe => dim(.55 - .45 * cos(f * 2 * pi)),
      Mode.pulse => dim(exp(-6 * f)),
      Mode.steps => [0xff0000, 0x00ff00, 0x0000ff][t.floor() % 3],
      Mode.blink => f < .5 ? s.value : 0,
      Mode.random => p[Random(t.floor()).nextInt(p.length)],
      Mode.custom => p[i],
    };
  }
}

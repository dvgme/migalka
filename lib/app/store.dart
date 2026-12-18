import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ble.dart';
import '../core/protocol.dart';
import '../features/effects.dart';

final store = ChangeNotifierProvider<Studio>(
  (ref) => throw UnimplementedError(),
);

class StripLink {
  final Ble transport;
  StripLink(this.transport);
  late final queue = CommandQueue(transport.fail);
  int? sentVoice, sentMode, sentSpeed, sentLevel;
  List<int>? lastColor;
  bool? sentReverse, micEnabled, sentPower;
  int epoch = 0;
  void invalidate() {
    epoch++;
    queue.clear();
    sentPower = sentReverse = micEnabled = null;
    sentVoice = sentMode = sentSpeed = sentLevel = null;
    lastColor = null;
  }
}

class Studio extends ChangeNotifier {
  final SharedPreferences db;
  final scanner = Ble(), engine = EffectEngine();
  final links = <String, StripLink>{};
  final selected = <String>{};
  final remembered = <String>{};
  int hz = 20;
  bool get auto => scanner.enabled;
  set auto(bool enabled) {
    scanner.enabled = enabled;
    for (final link in links.values) {
      link.transport.enabled = enabled;
      link.transport.schedule();
    }
  }

  Iterable<Profile> get connected =>
      links.values.map((l) => l.transport.active).whereType<Profile>();
  Iterable<Profile> get targets =>
      connected.where((p) => selected.contains(p.id));
  Ble get ble => targets.firstOrNull == null
      ? scanner
      : links[targets.first.id]!.transport;
  bool online(Profile p) => links[p.id]?.transport.active == p;
  bool get busy => uploading || links.values.any((l) => l.transport.busy);
  bool get grouped => targets.length > 1;
  bool get mixed => targets.map((p) => p.driver).toSet().length > 1;
  void clearQueues() {
    for (final link in links.values) {
      link.queue.clear();
    }
  }

  void lifecycle(bool value) {
    scanner.lifecycle(value);
    for (final link in links.values) {
      link.transport.lifecycle(value);
    }
  }

  void select(Iterable<Profile> profiles) {
    final list = profiles.where(online).toList();
    if (list.isEmpty || uploading) return;
    stop();
    for (final link in links.values) {
      link.invalidate();
    }
    selected
      ..clear()
      ..addAll(list.map((p) => p.id));
    last = list.first.id;
    power = true;
    changed();
  }

  void _update(StripLink link, Profile p) {
    final t = link.transport;
    if (links[p.id] != link || scanner.dead) return;
    if (t.active != null && !devices.contains(p)) devices.add(p);
    if (t.active != null &&
        remembered.contains(p.id) &&
        targets.isEmpty &&
        !devices.any((x) => x.auto && selected.contains(x.id))) {
      selected.add(p.id);
    }
    if (t.active != null && !remembered.contains(p.id)) {
      remembered.add(p.id);

      if (selected.isEmpty || !controllable(p)) {
        select([p]);
      } else if (controllable(p) && targets.every(controllable)) {
        select([...targets, p]);
      } else {
        select([p]);
      }

      save();
    }
    if (t.active == null) link.invalidate();
    if (targets.isEmpty && timer?.isActive == true) stop();
    notifyListeners();
  }

  Future<void> connect(Profile p, {bool restoring = false}) async {
    if (online(p) || uploading || scanner.dead) return;
    if (!restoring && busy) return;
    if (scanner.scanning) await scanner.stopScan();
    if (links[p.id]?.transport.target != p) {
      links.remove(p.id)?.transport.dispose();
    }
    final link = links.putIfAbsent(p.id, () {
      final l = StripLink(Ble()..enabled = auto);
      l.transport.addListener(() => _update(l, p));
      return l;
    });
    if (!restoring) remembered.remove(p.id);
    link.invalidate();
    link.transport.found.addAll(scanner.found);
    final oldSettings = (p.driver, p.advertised, p.service, p.characteristic);
    await link.transport.connect(p);
    if (restoring &&
        online(p) &&
        oldSettings != (p.driver, p.advertised, p.service, p.characteristic)) {
      save();
    }
    if (link.transport.error.isNotEmpty) scanner.fail(link.transport.error);
  }

  Future<void> disconnect(Profile p) async {
    final link = links.remove(p.id);
    if (link == null) return;
    link.invalidate();
    selected.remove(p.id);
    remembered.remove(p.id);
    if (targets.isEmpty && connected.isNotEmpty) {
      selected.add(connected.first.id);
    }
    last = targets.firstOrNull?.id ?? 'none';
    if (targets.isEmpty) stop();
    await link.transport.disconnect();
    link.transport.dispose();
    if (scanner.dead) return;
    changed();
    save();
  }

  Future<void> restoreLinks() async {
    for (final p in devices.toList()) {
      if (scanner.dead || !auto) return;
      if (p.auto && (remembered.contains(p.id) || last == p.id)) {
        await connect(p, restoring: true);
      }
    }
  }

  Scene scene = Scene('', 0x39e6c1);
  List<Scene> scenes = [];
  List<Profile> devices = [];
  bool power = true,
      haptic = true,
      restore = true,
      developer = false,
      filter = true;
  String lang = 'system', theme = 'dark', last = '';
  Timer? timer, saveTimer, accentTimer;
  late int accent;
  final clock = Stopwatch();

  late final AppLifecycleListener life;
  Studio(this.db) {
    try {
      final Json j = jsonDecode(db.getString('studio') ?? '{}');
      if (j.isNotEmpty) {
        for (final entry in (j['schedules'] as Json? ?? {}).entries) {
          schedules[entry.key] = [
            for (final item in entry.value) StripAlarm.from(item),
          ];
        }
        favorites.addAll(List<int>.from(j['favorites'] ?? []));
        sensitivity = j['sensitivity'] ?? 50;
        lang = j['lang'];
        theme = j['theme'];
        haptic = j['haptic'];
        restore = j['restore'];
        developer = j['developer'];
        auto = j['auto'];
        hz = j['hz'];
        last = j['last'];
        remembered.addAll(List<String>.from(j['connected'] ?? [last]));
        selected.addAll(List<String>.from(j['selected'] ?? [last]));
        devices = [for (final p in j['devices']) Profile.from(p)];
        scenes = [for (final s in j['scenes']) Scene.from(s)];
        if (restore) {
          scene = Scene.from(j['scene'])
            ..mode = Mode.solid
            ..hardware = null;
        }
      }
    } catch (e) {
      ble.fail(e);
    }
    accent = scene.value;
    scanner.addListener(notifyListeners);
    life = AppLifecycleListener(
      onPause: () {
        lifecycle(false);
        if (scene.hardware == null && voice == null) {
          stop();
        } else {
          clearQueues();
        }
        save();
      },
      onResume: () {
        lifecycle(true);
      },
    );
    remembered.remove('demo');
    selected.remove('demo');
    devices.removeWhere((p) => p.id == 'demo');
    if (last == 'demo') last = 'none';
    restoreLinks();
  }

  void stop() {
    timer?.cancel();
    clearQueues();

    scene.mode = Mode.solid;
    scene.hardware = null;
    voice = null;
    for (final link in links.values) {
      link.sentVoice = null;
      link.sentMode = null;
    }
  }

  Endpoint? endpoint(Profile p, VerifiedBleProtocol driver) {
    if (!driver.matches(p)) return null;
    final transport = links[p.id]?.transport;
    final lamp = BleLamp.byName(p.advertised);
    if (transport == null || lamp == null) return null;
    return lampEndpoint(transport.ports, lamp, driver);
  }

  bool get canControl => targets.isNotEmpty && targets.every(controllable);
  bool controllable(Profile p) {
    if (!online(p)) return false;
    final driver = protocol(p);
    return driver is VerifiedBleProtocol && endpoint(p, driver) != null;
  }

  final favorites = <int>{};
  int sensitivity = 50;
  int? voice;
  final schedules = <String, List<StripAlarm>>{};
  bool uploading = false;
  Future<bool> applyStrip(Profile p, int pixels, String order) async {
    final d = protocol(p);
    if (d is! EffectProtocol || !online(p) || uploading) return false;
    final packet = d.configureStrip(pixels, order);
    final ok = await _transfer(p, (_) => [packet]);
    if (ok) {
      p.pixels = p.appliedPixels = pixels;
      p.stripOrder = p.appliedOrder = order;
      save();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> upload(Profile p, List<StripAlarm> alarms) async {
    if (grouped || protocol(p) is! LedDmx03) return false;
    final ok = await _transfer(
      p,
      (d) => (d as LedDmx03).schedule(DateTime.now(), alarms),
    );
    if (ok) {
      schedules[p.id] = List.of(alarms);
      save();
    }
    return ok;
  }

  Future<bool> _transfer(
    Profile p,
    List<List<int>> Function(EffectProtocol) packets,
  ) async {
    final d = protocol(p);
    final link = links[p.id];
    if (link == null) return false;
    final ble = link.transport, queue = link.queue;
    if (uploading || ble.active != p || d is! EffectProtocol) return false;
    final e = endpoint(p, d);
    if (e == null) return false;
    uploading = true;
    timer?.cancel();
    clearQueues();
    notifyListeners();
    try {
      while (queue.busy) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      for (final packet in packets(d)) {
        if (!ble.foreground || ble.active != p || endpoint(p, d) != e) {
          return false;
        }
        await ble.send(e, packet, d.withoutResponse);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }

      return true;
    } catch (error) {
      ble.fail(error);
      return false;
    } finally {
      uploading = false;
      if (!ble.dead) {
        if (scene.mode != Mode.solid) scene.mode = Mode.solid;
        notifyListeners();
      }
    }
  }

  void listenToMusic(int style) {
    if (!supportsModes) return;
    stop();
    voice = style;
    power = true;
    render();
    changed();
  }

  bool get melk => ble.active != null && protocol(ble.active!) is MelkProtocol;
  bool get supportsModes =>
      canControl && !mixed && protocol(ble.active!) is EffectProtocol;

  void render({Profile? only}) {
    if (!scanner.foreground || uploading) return;
    final frame = engine.frame(scene, clock.elapsedMilliseconds / 1000);
    for (final p in targets.toList()) {
      if (only != null && only != p) continue;
      if (!controllable(p)) continue;
      _sendFrame(p, frame);
    }
  }

  void _sendFrame(Profile p, int frame) {
    final link = links[p.id]!, driver = protocol(p);
    final ble = link.transport, queue = link.queue;
    queue.hz = driver is LotusRgb ? hz.clamp(1, 10) : hz;
    final epoch = link.epoch;
    final on = power && scene.level > 0;
    final level = on ? p.brightness(scene.level) : 0;
    final hardware = scene.hardware,
        speed = scene.speed,
        reverse = scene.reverse,
        soundMode = voice;
    queue.add(() async {
      if (link.epoch != epoch || ble.active != p || !ble.foreground) return;
      if (driver is VerifiedBleProtocol) {
        final e = endpoint(p, driver);
        if (e != null) {
          final fast = writeWithoutResponse(e, driver)!;
          bool valid() =>
              link.epoch == epoch &&
              selected.contains(p.id) &&
              ble.active == p &&
              ble.foreground &&
              endpoint(p, driver) == e &&
              (power && scene.level > 0) == on &&
              scene.hardware == hardware &&
              voice == soundMode &&
              !uploading;
          Future<void> write(List<int> data) async {
            await ble.send(e, data, fast);
            await Future<void>.delayed(
              Duration(milliseconds: (1000 / queue.hz).ceil()),
            );
          }

          if (!valid()) return;
          if (link.sentPower != on) {
            link.sentPower = null;
            await write(driver.power(on));
            if (!valid()) return;
            link.sentPower = on;
            link.sentLevel = null;
            link.lastColor = null;
            link.micEnabled = null;
            link.sentVoice = null;
            link.sentMode = null;
          }
          if (!on) return;
          if (driver is MelkProtocol &&
              link.micEnabled != (soundMode != null)) {
            await write(driver.microphone(soundMode != null));
            if (!valid()) return;
            link.micEnabled = soundMode != null;
            link.sentVoice = null;
            link.lastColor = null;
          }
          if (soundMode != null && driver is EffectProtocol) {
            if (link.sentVoice != soundMode) {
              link.sentLevel = null;
              await write(driver.sound(soundMode));
              if (!valid()) return;
              link.sentVoice = soundMode;
            }
            await ble.send(e, driver.sensitivity(sensitivity), fast);
            return;
          }
          if (hardware != null) {
            if (driver is! EffectProtocol ||
                scene.melk != (driver is MelkProtocol)) {
              return;
            }
            link.lastColor = null;
            if (link.sentMode != hardware) {
              await write(driver.effect(hardware));
              if (!valid()) return;
              link.sentMode = hardware;
              link.sentLevel = null;
              link.sentSpeed = null;
              link.sentReverse = null;
            }
            if (link.sentLevel != level) {
              link.sentLevel = null;
              await write(driver.modeLevel(level));
              if (!valid()) return;
              link.sentLevel = level;
            }
            if (link.sentSpeed != speed) {
              await write(driver.speed(speed));
              if (!valid()) return;
              link.sentSpeed = speed;
            }
            if (driver is LedDmx03 &&
                reverse != null &&
                link.sentReverse != reverse) {
              await ble.send(e, driver.direction(reverse), fast);
              link.sentReverse = reverse;
            }
            return;
          }
          if (driver is HardwareBrightness) {
            if (link.sentMode != null) {
              link.sentLevel = null;
              link.lastColor = null;
            }
            link.sentMode = null;
            final packet = driver.encode(level == 0 ? 0 : frame, level);
            if (!listEquals(link.lastColor, packet)) {
              await write(packet);
              if (!valid()) return;
              link.lastColor = packet;
            }
            if (link.sentLevel != level) {
              await ble.send(e, driver.modeLevel(level), fast);
              if (!valid()) return;
              link.sentLevel = level;
            }
            return;
          }
          link.sentMode = null;
          // Clear dimming left by a hardware effect once, then vary RGB only.
          if (driver is LedDmx03 && link.sentLevel != 100) {
            await write(driver.modeLevel(100));
            if (!valid()) return;
            link.sentLevel = 100;
          }
          await ble.send(e, driver.encode(frame, level), fast);
        }
      }
    });
  }

  void tap() {
    if (haptic) HapticFeedback.selectionClick();
  }

  void change({int? value, Mode? mode, Scene? preset}) {
    voice = null;
    if (mode != null || value != null) {
      scene.hardware = null;
    }
    if (preset != null) {
      scene = Scene.from(preset.toJson());
      mode = scene.mode;
      power = true;
    }
    if (value != null) {
      scene.value = value;
      mode = Mode.solid;
    }
    if (mode != null) {
      timer?.cancel();
      clock
        ..reset()
        ..start();
      scene.mode = mode;
      if (mode != Mode.solid && canControl) {
        timer = Timer.periodic(
          const Duration(milliseconds: 40),
          (_) => render(),
        );
      }
    }
    render();
    changed();
  }

  void changed() {
    // Defer expensive Material palette generation until the drag settles.
    accentTimer?.cancel();
    if (accent != scene.value) {
      accentTimer = Timer(const Duration(milliseconds: 160), () {
        accent = scene.value;
        notifyListeners();
      });
    }
    notifyListeners();
    saveTimer?.cancel();
    saveTimer = Timer(const Duration(milliseconds: 250), save);
  }

  void save() {
    db
        .setString(
          'studio',
          jsonEncode({
            'lang': lang,
            'sensitivity': sensitivity,
            'theme': theme,
            'haptic': haptic,
            'restore': restore,
            'developer': developer,
            'auto': auto,
            'connected': remembered.toList(),
            'selected': selected.toList(),
            'hz': hz,
            'last': last,
            'devices': devices,
            'scenes': scenes,
            'favorites': favorites.toList(),
            'schedules': schedules,
            'scene': scene,
          }),
        )
        .catchError((Object e) {
          ble.fail(e);
          return false;
        });
  }

  void reset() {
    lang = 'system';
    theme = 'dark';
    haptic = restore = auto = true;
    developer = false;
    hz = 20;
    changed();
  }

  @override
  void dispose() {
    accentTimer?.cancel();
    saveTimer?.cancel();
    save();
    timer?.cancel();
    clearQueues();
    life.dispose();
    scanner.dispose();
    for (final link in links.values) {
      link.transport.dispose();
    }

    super.dispose();
  }
}

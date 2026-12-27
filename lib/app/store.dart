import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/ble.dart';
import '../core/command_queue.dart';
import '../core/protocol.dart';
import '../features/catalog.dart';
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
  final groups = <String, Set<String>>{};
  bool _connectingGroup = false;
  Future<void> _modeWrite = Future<void>.value();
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
  bool get busy =>
      _connectingGroup ||
      uploading ||
      links.values.any((l) => l.transport.busy);
  bool get grouped => targets.length > 1;
  bool get controlsGroupBrightness => selected.length > 1;
  bool get mixed => targets.map((p) => p.driver).toSet().length > 1;
  void clearQueues() {
    for (final link in links.values) {
      link.invalidate();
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
    selected
      ..clear()
      ..addAll(list.map((p) => p.id));
    last = list.first.id;
    _showLight(list.first);
    power = true;
    changed();
  }

  void _showLight(Profile p) {
    scene.value = p.lastColor ?? scene.value;
    scene.level = p.lastLevel ?? scene.level;
  }

  bool availableGroupName(String name, {String? current}) =>
      name.isNotEmpty &&
      !groups.keys.any(
        (key) => key != current && key.toLowerCase() == name.toLowerCase(),
      );

  void saveGroup(String name, {bool replace = false}) {
    final allowed = replace
        ? groups.containsKey(name)
        : availableGroupName(name);
    final members = targets.where(controllable).map((p) => p.id).toSet();
    if (busy || !allowed || members.length < 2) return;
    groups[name] = members;
    changed();
  }

  void renameGroup(String current, String name) {
    if (busy || !availableGroupName(name, current: current)) return;
    final members = groups.remove(current);
    if (members == null) return;
    groups[name] = members;
    changed();
  }

  void removeGroup(String name) {
    if (!busy && groups.remove(name) != null) changed();
  }

  Future<bool> openGroup(String name) async {
    final ids = groups[name];
    if (busy || ids == null) return false;
    final members = devices.where((p) => ids.contains(p.id)).toList();
    _connectingGroup = true;
    notifyListeners();
    try {
      for (final p in members) {
        if (scanner.dead || !scanner.foreground) return false;
        if (!online(p)) await connect(p, restoring: true);
      }
      if (scanner.dead || !scanner.foreground) return false;
      final ready = members.where(controllable).toList();
      if (ready.isNotEmpty) select(ready);
      return ready.length == ids.length;
    } finally {
      _connectingGroup = false;
      if (!scanner.dead) changed();
    }
  }

  void _update(StripLink link, Profile p) {
    final t = link.transport;
    if (links[p.id] != link || scanner.dead) return;
    if (t.active != null && !devices.contains(p)) devices.add(p);
    if (!_connectingGroup &&
        t.active != null &&
        remembered.contains(p.id) &&
        targets.isEmpty &&
        !devices.any((x) => x.auto && selected.contains(x.id))) {
      selected.add(p.id);
    }
    if (t.active != null && remembered.add(p.id)) {
      if (!_connectingGroup) {
        if (selected.isEmpty || !controllable(p)) {
          select([p]);
        } else if (targets.every(controllable)) {
          select([...targets, p]);
        } else {
          select([p]);
        }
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
      final next = connected.first;
      selected.add(next.id);
      _showLight(next);
    }
    last = targets.firstOrNull?.id ?? 'none';
    if (targets.isEmpty) stop();
    await link.transport.disconnect();
    link.transport.dispose();
    if (scanner.dead) return;
    changed();
    save();
  }

  Future<void> forget(Profile p) async {
    await disconnect(p);
    if (scanner.dead) return;
    devices.remove(p);
    selected.remove(p.id);
    remembered.remove(p.id);
    schedules.remove(p.id);
    if (last == p.id) last = 'none';
    for (final ids in groups.values) {
      ids.remove(p.id);
    }
    groups.removeWhere((_, ids) => ids.length < 2);
    changed();
    save();
  }

  Future<void> restoreLinks() async {
    for (final p in devices.toList()) {
      if (scanner.dead || _connectingGroup || !auto) return;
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
        final deviceIds = devices.map((p) => p.id).toSet()..remove('demo');
        for (final entry in (j['groups'] as Json? ?? {}).entries) {
          final ids = Set<String>.from(entry.value).intersection(deviceIds);
          if (ids.length > 1) groups[entry.key] = ids;
        }
        scenes = [for (final s in j['scenes']) Scene.from(s)];
        if (restore) {
          scene = Scene.from(j['scene'])
            ..mode = Mode.solid
            ..hardware = null;
          final lastStrip = devices.where((p) => p.id == last).firstOrNull;
          if (lastStrip != null && selected.contains(lastStrip.id)) {
            _showLight(lastStrip);
          }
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

  int outputBrightness(Profile p) {
    if (!power) return 0;
    final level = controlsGroupBrightness
        ? scene.level * p.groupBrightness / 100
        : scene.level;
    return p.brightness(level);
  }

  void setGroupBrightness(Profile p, int value) {
    if (!controlsGroupBrightness ||
        !selected.contains(p.id) ||
        !controllable(p) ||
        uploading) {
      return;
    }
    final previous = p.groupBrightness;
    p.groupBrightness = value;
    if (p.groupBrightness == previous) return;
    render(only: p);
    changed();
  }

  final favorites = <int>{};
  int sensitivity = 50;
  int? voice;
  final schedules = <String, List<StripAlarm>>{};
  bool uploading = false;
  Future<bool> applyStrip(Profile p, int pixels, String order) async {
    final d = protocol(p);
    if (d is! EffectProtocol || !online(p) || uploading) return false;
    final ok = await _transfer(p, d, () => [d.configureStrip(pixels, order)]);
    if (ok) {
      p.pixels = p.appliedPixels = pixels;
      p.stripOrder = p.appliedOrder = order;
      save();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> upload(Profile p, List<StripAlarm> alarms) async {
    final d = scheduleController;
    if (d == null || ble.active != p) return false;
    final ok = await _transfer(p, d, () => d.schedule(DateTime.now(), alarms));
    if (ok) {
      schedules[p.id] = List.of(alarms);
      save();
    }
    return ok;
  }

  Future<bool> _transfer(
    Profile p,
    VerifiedBleProtocol driver,
    List<List<int>> Function() packets,
  ) async {
    final link = links[p.id];
    if (link == null) return false;
    final ble = link.transport, queue = link.queue;
    if (_connectingGroup || uploading || ble.active != p) return false;
    final e = endpoint(p, driver);
    if (e == null) return false;
    final fast = writeWithoutResponse(e, driver)!;
    bool valid() =>
        ble.foreground && ble.active == p && endpoint(p, driver) == e;
    uploading = true;
    timer?.cancel();
    clearQueues();
    notifyListeners();
    try {
      await queue.idle;
      for (final packet in packets()) {
        if (!valid()) return false;
        await ble.send(e, packet, fast);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      return valid();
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
    if (style < 0 || style >= musicModes) return;
    stop();
    voice = style;
    power = true;
    render(replaceable: false);
    changed();
  }

  LedControllerProtocol? get _activeProtocol {
    final p = ble.active;
    return p == null ? null : protocol(p);
  }

  bool get melk => switch (_activeProtocol) {
    BuiltInEffects(:final usesMelkModes) => usesMelkModes,
    _ => false,
  };
  bool get supportsModes =>
      canControl && targets.every((p) => protocol(p) is BuiltInEffects);
  bool get mixedModeCatalogs {
    final primaryMelk = melk;
    return targets
        .map(protocol)
        .whereType<BuiltInEffects>()
        .any((driver) => driver.usesMelkModes != primaryMelk);
  }

  List<StripEffect> get stripModes =>
      stripModeCatalog(melk: melk, common: mixedModeCatalogs);

  int? get activeStripMode {
    final id = scene.hardware;
    return id == null
        ? null
        : translateStripMode(id, fromMelk: scene.melk, toMelk: melk);
  }

  bool canPlayStripMode(Scene preset) {
    final hardware = preset.hardware;
    if (hardware == null || !supportsModes) return false;
    final primaryMelk = melk, common = mixedModeCatalogs;
    if (!common && preset.melk != primaryMelk) return false;
    final id = translateStripMode(
      hardware,
      fromMelk: preset.melk,
      toMelk: primaryMelk,
    );
    return stripModeCatalog(
      melk: primaryMelk,
      common: common,
    ).any((mode) => mode.id == id);
  }

  int get musicModes {
    final driver = _activeProtocol;
    return canControl && !mixed && driver is ControllerMusic
        ? driver.musicModes
        : 0;
  }

  bool get supportsMusic => musicModes > 0;
  ControllerSchedule? get scheduleController {
    final driver = _activeProtocol;
    return canControl && !grouped && driver is ControllerSchedule
        ? driver
        : null;
  }

  void render({Profile? only, bool replaceable = true}) {
    if (!scanner.foreground || uploading) return;
    final frame = engine.frame(scene, clock.elapsedMilliseconds / 1000);
    for (final p in targets.toList()) {
      if (only != null && only != p) continue;
      if (!controllable(p)) continue;
      _sendFrame(p, frame, replaceable: replaceable);
    }
  }

  Future<bool> _writeStripMode(Future<bool> Function() writeMode) async {
    // Keep effect writes to different controllers in order, even when a write fails.
    final previous = _modeWrite;
    final done = Completer<void>();
    _modeWrite = done.future;
    try {
      await previous;
      return await writeMode();
    } finally {
      done.complete();
    }
  }

  void _sendFrame(Profile p, int frame, {required bool replaceable}) {
    final link = links[p.id]!, driver = protocol(p);
    if (driver is! VerifiedBleProtocol) return;
    final e = endpoint(p, driver);
    if (e == null) return;
    final ble = link.transport, queue = link.queue;
    final fast = writeWithoutResponse(e, driver)!;
    queue.hz = driver is LotusRgb ? hz.clamp(1, 10) : hz;
    final epoch = link.epoch;
    final level = outputBrightness(p);
    final on = level > 0, groupBrightness = controlsGroupBrightness;
    final mode = scene.hardware;
    final modeDriver = driver is BuiltInEffects ? driver : null;
    final hardware = mode != null && modeDriver != null
        ? translateStripMode(
            mode,
            fromMelk: scene.melk,
            toMelk: modeDriver.usesMelkModes,
          )
        : null;
    if (mode != null && hardware == null) return;
    final speed = scene.speed,
        reverse = scene.reverse,
        soundMode = voice,
        soundSensitivity = sensitivity;
    bool valid() =>
        link.epoch == epoch &&
        selected.contains(p.id) &&
        ble.active == p &&
        ble.foreground &&
        endpoint(p, driver) == e &&
        !uploading;
    Future<bool> write(List<int> data) => queue.write(
      () => ble.send(e, data, fast),
      valid: valid,
      retryOn: isBusyWrite,
    );

    Future<bool> writeModeLevel(BuiltInEffects driver) async {
      if (link.sentLevel == level) return true;
      link.sentLevel = null;
      if (!await write(driver.modeLevel(level))) return false;
      link.sentLevel = level;
      return true;
    }

    queue.add(() async {
      if (!valid()) return;
      if (link.sentPower != on) {
        link.sentPower = null;
        if (!await write(driver.power(on))) return;
        link.sentPower = on;
        link.sentLevel = null;
        link.lastColor = null;
        link.micEnabled = null;
        link.sentVoice = null;
        link.sentMode = null;
      }
      if (!on) return;
      if (driver is SwitchableMicrophone &&
          link.micEnabled != (soundMode != null)) {
        if (!await write(driver.microphone(soundMode != null))) return;
        link.micEnabled = soundMode != null;
        link.sentVoice = null;
        link.lastColor = null;
      }
      if (soundMode != null && driver is ControllerMusic) {
        if (link.sentVoice != soundMode) {
          link.sentLevel = null;
          if (!await write(driver.sound(soundMode))) return;
          link.sentVoice = soundMode;
        }
        if (groupBrightness &&
            modeDriver != null &&
            !await writeModeLevel(modeDriver)) {
          return;
        }
        await write(driver.sensitivity(soundSensitivity));
        return;
      }
      if (hardware != null && modeDriver != null) {
        link.lastColor = null;
        if (link.sentMode != hardware) {
          if (!await _writeStripMode(
            () => write(modeDriver.effect(hardware)),
          )) {
            return;
          }
          link.sentMode = hardware;
          link.sentLevel = null;
          link.sentSpeed = null;
          link.sentReverse = null;
        }
        if (!await writeModeLevel(modeDriver)) return;
        if (link.sentSpeed != speed) {
          if (!await write(modeDriver.speed(speed))) return;
          link.sentSpeed = speed;
        }
        if (driver is LedDmx03 &&
            reverse != null &&
            link.sentReverse != reverse) {
          if (!await write(driver.direction(reverse))) return;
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
        final packet = driver.encode(frame, level);
        if (!listEquals(link.lastColor, packet)) {
          if (!await write(packet)) return;
          link.lastColor = packet;
        }
        if (link.sentLevel != level && await write(driver.modeLevel(level))) {
          link.sentLevel = level;
        }
        return;
      }
      link.sentMode = null;
      // Clear dimming left by a hardware effect once, then vary RGB only.
      if (driver is LedDmx03 && link.sentLevel != 100) {
        if (!await write(driver.modeLevel(100))) return;
        link.sentLevel = 100;
      }
      await write(driver.encode(frame, level));
    }, replaceable: replaceable);
  }

  void tap() {
    if (haptic) HapticFeedback.selectionClick();
  }

  void togglePower() {
    power = !power;
    change(mode: Mode.solid, rememberLight: power);
  }

  void change({
    int? value,
    Mode? mode,
    Scene? preset,
    bool rememberLight = true,
  }) {
    if (preset != null &&
        preset.hardware != null &&
        !canPlayStripMode(preset)) {
      return;
    }
    final replaceable = mode == null && preset == null;
    voice = null;
    if (mode != null || value != null) {
      scene.hardware = null;
    }
    if (preset != null) {
      scene = Scene.from(preset.toJson());
      if (scene.hardware != null && mixedModeCatalogs) scene.reverse = false;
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
    if (rememberLight) {
      for (final p in targets.where(controllable)) {
        p.lastColor = scene.value;
        p.lastLevel = scene.level;
      }
    }
    render(replaceable: replaceable);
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
            'groups': groups.map((name, ids) => MapEntry(name, ids.toList())),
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

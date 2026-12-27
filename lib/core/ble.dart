import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' hide License;
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as f show License;
import 'package:permission_handler/permission_handler.dart';

import 'protocol.dart';

String hex(Iterable<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join(' ').toUpperCase();

bool isBusyWrite(Object error) => switch (error) {
  PlatformException(code: 'writeCharacteristic', :final message) =>
    message?.contains('ERROR_GATT_WRITE_REQUEST_BUSY') ?? false,
  FlutterBluePlusException(
    platform: ErrorPlatform.android,
    function: 'writeCharacteristic',
    code: 0x84,
  ) =>
    true,
  _ => false,
};

class Endpoint {
  final String service, id, flags;
  final bool read, write, fast, notify;
  final BluetoothCharacteristic _c;
  Endpoint(this._c)
    : service = _c.serviceUuid.str,
      id = _c.uuid.str,
      read = _c.properties.read,
      write = _c.properties.write,
      fast = _c.properties.writeWithoutResponse,
      notify = _c.properties.notify || _c.properties.indicate,
      flags = [
        if (_c.properties.read) 'R',
        if (_c.properties.write) 'W',
        if (_c.properties.writeWithoutResponse) 'WNR',
        if (_c.properties.notify) 'Notify',
        if (_c.properties.indicate) 'Indicate',
        if (_c.properties.broadcast) 'Broadcast',
        if (_c.properties.authenticatedSignedWrites) 'Signed',
        if (_c.properties.extendedProperties) 'Extended',
      ].join(' · ');
}

bool? writeWithoutResponse(Endpoint endpoint, VerifiedBleProtocol driver) {
  if (driver.withoutResponse ? endpoint.fast : endpoint.write) {
    return driver.withoutResponse;
  }
  if (driver is RgbLampProtocol &&
      (driver.withoutResponse ? endpoint.write : endpoint.fast)) {
    return !driver.withoutResponse;
  }
  return null;
}

Endpoint? lampEndpoint(
  Iterable<Endpoint> ports,
  BleLamp lamp,
  VerifiedBleProtocol driver,
) {
  final matches = ports.where(
    (e) =>
        e.service.toLowerCase() == lamp.service &&
        e.id.toLowerCase() == lamp.characteristic,
  );
  final endpoint = matches.length == 1 ? matches.single : null;
  return endpoint != null && writeWithoutResponse(endpoint, driver) != null
      ? endpoint
      : null;
}

class Ble extends ChangeNotifier {
  final found = <String, (String, int)>{},
      log = <String>[],
      ports = <Endpoint>[],
      services = <String>[];
  final listening = <Endpoint, StreamSubscription<List<int>>>{};
  StreamSubscription<List<ScanResult>>? results;
  StreamSubscription<BluetoothConnectionState>? link;
  StreamSubscription<BluetoothAdapterState>? adapter;
  BluetoothDevice? device;
  Profile? target, active;
  bool scanning = false,
      busy = false,
      foreground = true,
      enabled = true,
      dead = false;
  String status = 'idle', error = '';
  Timer? retry;
  void update() {
    if (!dead) notifyListeners();
  }

  void record(String s) {
    log.insert(0, '${DateTime.now()}  $s');
    if (log.length > 300) log.removeLast();
    update();
  }

  void fail(Object e) {
    error = e.toString();
    record('! $error');
  }

  Future<void> guard(Future<void> Function() task) async {
    try {
      await task();
    } catch (e) {
      fail(e);
    }
  }

  Future<void> ready() async {
    error = '';
    if (Platform.isAndroid) {
      final sdk = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
      final permissions = sdk >= 31
          ? [Permission.bluetoothScan, Permission.bluetoothConnect]
          : [Permission.locationWhenInUse];
      if ((await permissions.request()).values.any((x) => !x.isGranted)) {
        status = 'permission';
        throw StateError('Bluetooth permission');
      }
    }
    adapter ??= FlutterBluePlus.adapterState.listen((s) {
      if (s == BluetoothAdapterState.unauthorized) {
        status = 'permission';
      }
      if (s == BluetoothAdapterState.off) {
        status = 'off';
        active = null;
      }
      if (s == BluetoothAdapterState.on &&
          (status == 'off' || status == 'permission')) {
        status = 'idle';
        schedule();
      }
      update();
    }, onError: fail);
    final s = await FlutterBluePlus.adapterState
        .firstWhere((s) => s != BluetoothAdapterState.unknown)
        .timeout(const Duration(seconds: 10));
    if (s != BluetoothAdapterState.on) {
      status = s == BluetoothAdapterState.unauthorized ? 'permission' : 'off';
      throw StateError(s.name);
    }
  }

  Future<void> stopScan() => guard(FlutterBluePlus.stopScan);
  Future<void> scan() => guard(() async {
    if (scanning || busy) return;
    scanning = true;
    found.clear();
    update();
    try {
      await ready();
      await results?.cancel();
      results = FlutterBluePlus.onScanResults.listen((rows) {
        for (final r in rows) {
          found[r.device.remoteId.str] = (
            r.advertisementData.advName.isEmpty
                ? r.device.platformName
                : r.advertisementData.advName,
            r.rssi,
          );
        }
        update();
      }, onError: fail);
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 9));
      await FlutterBluePlus.isScanning.where((s) => !s).first;
    } finally {
      scanning = false;
      update();
    }
  });
  void schedule() {
    retry?.cancel();
    final p = target;
    if (!dead &&
        foreground &&
        enabled &&
        p != null &&
        p.auto &&
        active == null &&
        status != 'off' &&
        status != 'permission') {
      retry = Timer(const Duration(seconds: 6), () => connect(p));
    }
  }

  Future<void> close() async {
    await link?.cancel();
    link = null;
    for (final s in listening.values) {
      await s.cancel();
    }
    listening.clear();
    ports.clear();
    services.clear();
    active = null;
    final d = device;
    device = null;
    if (d != null) await guard(() => d.disconnect());
  }

  Future<void> disconnect() async {
    target = null;
    retry?.cancel();
    await close();
    status = 'idle';
    update();
  }

  Future<void> connect(Profile p) async {
    if (busy || dead) return;
    busy = true;
    target = p;
    retry?.cancel();
    status = 'connecting';
    error = '';
    update();
    try {
      await close();

      await ready();
      if (scanning) await FlutterBluePlus.stopScan();
      if (target != p || dead) return;
      final d = device = BluetoothDevice.fromId(p.id);
      await d.connect(
        license: const bool.fromEnvironment('COMMERCIAL')
            ? f.License.commercial
            : f.License.nonprofit,
        timeout: const Duration(seconds: 12),
      );
      final list = await d.discoverServices();
      if (target != p || dead || !d.isConnected) {
        await d.disconnect();
        return;
      }
      for (final s in list) {
        services.add(s.uuid.str);
        ports.addAll(s.characteristics.map(Endpoint.new));
      }
      final scanName = found[p.id]?.$1 ?? '';
      if (scanName.isNotEmpty) {
        p.advertised = scanName;
      } else if (p.advertised.isEmpty && d.platformName.isNotEmpty) {
        p.advertised = d.platformName;
      }
      final lamp = BleLamp.byName(p.advertised);
      if (lamp != null &&
          (p.driver == 'LED DMX' || p.driver == lamp.driver) &&
          p.service.isEmpty &&
          p.characteristic.isEmpty &&
          lampEndpoint(ports, lamp, lamp.create(p)) != null) {
        p.driver = lamp.driver;
        p.service = lamp.service;
        p.characteristic = lamp.characteristic;
      }
      link = d.connectionState.listen((s) {
        if (s == BluetoothConnectionState.disconnected && device == d) {
          active = null;
          if (status != 'off') {
            status = 'lost';
          }
          record('Disconnected ${d.disconnectReason}');
          schedule();
        }
      }, onError: fail);
      if (target == p && !dead) {
        active = p;
        status = 'connected';
        record('✓ ${p.name}');
      }
    } catch (e) {
      if (status == 'connecting') status = 'lost';
      fail(e);
      await close();
    } finally {
      busy = false;
      update();
      if (active == null) schedule();
    }
  }

  void check(Endpoint e) {
    if (active == null || !ports.contains(e)) throw StateError('Disconnected');
  }

  Future<void> read(Endpoint e) => guard(() async {
    check(e);
    final b = await e._c.read();
    record('← ${e.id} ${hex(b)}');
  });
  Future<void> toggle(Endpoint e) => guard(() async {
    check(e);
    if (listening.containsKey(e)) {
      await e._c.setNotifyValue(false);
      await listening.remove(e)?.cancel();
    } else {
      final sub = e._c.onValueReceived.listen(
        (b) => record('↙ ${e.id} ${hex(b)}'),
        onError: fail,
      );
      try {
        await e._c.setNotifyValue(true);
        check(e);
        listening[e] = sub;
      } catch (_) {
        await sub.cancel();
        rethrow;
      }
    }
    update();
  });
  Future<void> send(Endpoint e, List<int> b, bool fast) async {
    check(e);
    await e._c.write(b, withoutResponse: fast);
    record('→ ${e.id} ${hex(b)}');
  }

  void lifecycle(bool value) {
    foreground = value;
    if (value) {
      schedule();
    } else {
      retry?.cancel();
      if (scanning) guard(FlutterBluePlus.stopScan);
    }
  }

  @override
  void dispose() {
    dead = true;
    lifecycle(false);
    results?.cancel();
    adapter?.cancel();
    disconnect();
    super.dispose();
  }
}

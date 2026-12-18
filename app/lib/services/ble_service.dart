import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../config.dart';
import '../models/models.dart';

enum BleLinkEvent { connected, lost, reconnected, failed, badData }

/// Client Bluetooth Low Energy : se connecte au bracelet « GreenGlass », reçoit les mesures (JSON)
/// et envoie des commandes (mode démo du firmware, tension saisie...).
class BleService {
  final StreamController<Vitals> _vitals = StreamController<Vitals>.broadcast();
  final StreamController<BleLinkEvent> _events = StreamController<BleLinkEvent>.broadcast();
  Stream<Vitals> get vitals => _vitals.stream;
  Stream<BleLinkEvent> get events => _events.stream;

  Stream<List<ScanResult>> get scanResults => FlutterBluePlus.scanResults;
  Stream<bool> get isScanning => FlutterBluePlus.isScanning;
  Stream<BluetoothAdapterState> get adapterState => FlutterBluePlus.adapterState;

  BluetoothDevice? _device;
  BluetoothCharacteristic? _cmd;
  StreamSubscription<BluetoothConnectionState>? _connSub;
  StreamSubscription<List<int>>? _dataSub;
  bool _userDisconnect = false;
  bool _reconnecting = false;
  int _badCount = 0;

  Future<bool> supported() => FlutterBluePlus.isSupported;

  Future<void> startScan() async {
    await FlutterBluePlus.startScan(
      withServices: [Guid(AppConfig.serviceUuid)],
      timeout: const Duration(seconds: 12),
    );
  }

  Future<void> stopScan() async {
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  Future<void> turnOnAdapter() async {
    try {
      await FlutterBluePlus.turnOn();
    } catch (_) {}
  }

  Future<void> connect(BluetoothDevice device) async {
    _userDisconnect = false;
    _device = device;
    await stopScan();
    await device.connect(timeout: const Duration(seconds: 15));
    await _setup(device);
    await _connSub?.cancel();
    _connSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected && !_userDisconnect && !_reconnecting) {
        _events.add(BleLinkEvent.lost);
        _reconnect();
      }
    });
    _events.add(BleLinkEvent.connected);
  }

  Future<void> _setup(BluetoothDevice device) async {
    final services = await device.discoverServices();
    BluetoothCharacteristic? data;
    BluetoothCharacteristic? cmd;
    final svcGuid = Guid(AppConfig.serviceUuid);
    final dataGuid = Guid(AppConfig.dataCharUuid);
    final cmdGuid = Guid(AppConfig.cmdCharUuid);
    for (final s in services) {
      if (s.uuid == svcGuid) {
        for (final c in s.characteristics) {
          if (c.uuid == dataGuid) data = c;
          if (c.uuid == cmdGuid) cmd = c;
        }
      }
    }
    if (data == null) {
      throw Exception('Service GreenGlass introuvable : vérifiez les UUID (CONTRAT_BLE.md).');
    }
    _cmd = cmd;
    _badCount = 0;
    await _dataSub?.cancel();
    _dataSub = data.onValueReceived.listen(_onData);
    await data.setNotifyValue(true);
  }

  void _onData(List<int> value) {
    final text = utf8.decode(value, allowMalformed: true);
    final v = Vitals.tryParse(text);
    if (v != null) {
      _badCount = 0;
      _vitals.add(v);
    } else {
      _badCount++;
      if (_badCount == 5) _events.add(BleLinkEvent.badData);
    }
  }

  Future<void> _reconnect() async {
    final d = _device;
    if (d == null) return;
    _reconnecting = true;
    try {
      for (var i = 0; i < 4 && !_userDisconnect; i++) {
        await Future<void>.delayed(Duration(seconds: 2 + i * 2));
        if (_userDisconnect) return;
        try {
          await d.connect(timeout: const Duration(seconds: 12));
          await _setup(d);
          _events.add(BleLinkEvent.reconnected);
          return;
        } catch (_) {}
      }
      if (!_userDisconnect) _events.add(BleLinkEvent.failed);
    } finally {
      _reconnecting = false;
    }
  }

  /// Envoie une commande JSON au bracelet. Renvoie false si la liaison n'est pas disponible.
  Future<bool> sendCommand(Map<String, dynamic> cmd) async {
    final c = _cmd;
    if (c == null) return false;
    try {
      await c.write(utf8.encode(jsonEncode(cmd)));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> disconnect() async {
    _userDisconnect = true;
    await _dataSub?.cancel();
    _dataSub = null;
    await _connSub?.cancel();
    _connSub = null;
    try {
      await _device?.disconnect();
    } catch (_) {}
    _device = null;
    _cmd = null;
  }
}

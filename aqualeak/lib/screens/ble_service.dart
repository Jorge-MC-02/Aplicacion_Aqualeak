import 'dart:async';
import 'dart:convert';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import '../models/aqualeak_telemetry.dart';

/// Conexión BLE directa con el ESP32 (respaldo cuando no hay internet).
class BleService {
  static const String _svc = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';
  static const String _cmd = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';
  static const String _tel = '6e400003-b5a3-f393-e0a9-e50e24dcca9e';

  /// Debe ser igual a BLE_CLAVE en el firmware del ESP32.
  static const String clave = '1234';

  BluetoothDevice? _device;
  BluetoothCharacteristic? _cmdChar;
  StreamSubscription<List<int>>? _dataSub;
  StreamSubscription<BluetoothConnectionState>? _stateSub;

  Map<String, dynamic>? _lastData;
  DateTime? _lastDataAt;
  DateTime _lastAttempt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _connecting = false;

  bool get connected => _device != null && _cmdChar != null;

  /// Conecta si hace falta. [cooldown] evita escanear sin parar cuando el
  /// ESP32 no está cerca (cada escaneo bloquea unos segundos).
  Future<bool> ensureConnected({
    Duration cooldown = const Duration(seconds: 20),
  }) async {
    if (connected) return true;
    if (_connecting) return false;
    if (DateTime.now().difference(_lastAttempt) < cooldown) return false;
    _lastAttempt = DateTime.now();
    _connecting = true;
    try {
      return await _connect();
    } catch (_) {
      await disconnect();
      return false;
    } finally {
      _connecting = false;
    }
  }

  Future<bool> _connect() async {
    await FlutterBluePlus.startScan(
      withServices: [Guid(_svc)],
      timeout: const Duration(seconds: 5),
    );
    final results = await FlutterBluePlus.scanResults
        .firstWhere((r) => r.isNotEmpty)
        .timeout(const Duration(seconds: 6));
    await FlutterBluePlus.stopScan();

    final device = results.first.device;
    await device.connect(
      license: License.free, // uso personal / educativo
      timeout: const Duration(seconds: 8),
    );
    _device = device;

    _stateSub = device.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) {
        _cmdChar = null;
        _device = null;
      }
    });

    try {
      await device.requestMtu(247);
    } catch (_) {}

    for (final s in await device.discoverServices()) {
      if (s.uuid != Guid(_svc)) continue;
      for (final c in s.characteristics) {
        if (c.uuid == Guid(_cmd)) _cmdChar = c;
        if (c.uuid == Guid(_tel)) {
          await c.setNotifyValue(true);
          _dataSub = c.onValueReceived.listen((v) {
            try {
              _lastData = jsonDecode(utf8.decode(v)) as Map<String, dynamic>;
              _lastDataAt = DateTime.now();
            } catch (_) {}
          });
        }
      }
    }
    return connected;
  }

  /// Envía un comando: "clave|metodo|valor".
  Future<bool> sendCommand(String method, bool value) async {
    if (!connected) return false;
    try {
      await _cmdChar!.write(utf8.encode('$clave|$method|$value'));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Convierte el último dato recibido por BLE. Devuelve null si es viejo.
  AquaLeakTelemetry? toTelemetry(AquaLeakTelemetry cur, String time) {
    final d = _lastData;
    final at = _lastDataAt;
    if (d == null || at == null) return null;
    if (DateTime.now().difference(at) > const Duration(seconds: 10)) {
      return null;
    }

    double n(String k, double f) => (d[k] is num) ? (d[k] as num).toDouble() : f;
    bool b(String k, bool f) => d[k] is bool ? d[k] as bool : f;

    final inF = n('fe', cur.inputFlow);
    final outF = n('fs', cur.outputFlow);
    return AquaLeakTelemetry(
      inputFlow: inF,
      outputFlow: outF,
      flowDifference: n('d', (inF - outF).abs()),
      systemPressure: n('p', cur.systemPressure),
      isGatewayOnline: true,
      lastUpdate: time,
      isMainValveOpen: b('vp', cur.isMainValveOpen),
      isEmergencyValveOpen: b('ve', cur.isEmergencyValveOpen),
      status: b('f', false) ? SystemStatus.leakDetected : SystemStatus.normal,
      lastRfidUid: cur.lastRfidUid,
      isRfidAuthorized: cur.isRfidAuthorized,
      flowBalanceStatus: cur.flowBalanceStatus,
      microLeakStatus: cur.microLeakStatus,
      operationalStability: cur.operationalStability,
      maintenanceStatus: cur.maintenanceStatus,
    );
  }

  Future<void> disconnect() async {
    await _dataSub?.cancel();
    await _stateSub?.cancel();
    _dataSub = null;
    _stateSub = null;
    try {
      await _device?.disconnect();
    } catch (_) {}
    _device = null;
    _cmdChar = null;
    _lastData = null;
  }
}

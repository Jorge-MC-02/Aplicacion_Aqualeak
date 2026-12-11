import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/aqualeak_telemetry.dart';

class ThingsBoardService {
  final String baseUrl;
  final String deviceId;
  final String apiKey;

  ThingsBoardService({
    required this.baseUrl,
    required this.deviceId,
    required this.apiKey,
  });

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'X-Authorization': 'ApiKey $apiKey',
      };

  /// Obtiene los últimos valores de telemetría del dispositivo desde ThingsBoard.
  Future<AquaLeakTelemetry?> fetchLatestTelemetry({
    required AquaLeakTelemetry current,
    required String formattedTime,
  }) async {
    final keys = [
      'flujo_entrada_Lmin',
      'flujo_salida_Lmin',
      'presion_bar',
      'rfid_uid',
      'rfid_autorizado',
      'fuga_detectada',
      'diferencia_Lmin',
      'estado',
      'valvula_emergencia_abierta',
      'valvula_principal_abierta',
    ].join(',');

    final uri = Uri.parse(
      '$baseUrl/api/plugins/telemetry/DEVICE/$deviceId/values/timeseries?keys=$keys',
    );

    final response =
        await http.get(uri, headers: _headers).timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      return null;
    }

    final Map<String, dynamic> body = jsonDecode(response.body);

    double parseDouble(String key, double fallback) {
      final list = body[key];
      if (list is List && list.isNotEmpty) {
        final val = list.first['value'];
        if (val is num) return val.toDouble();
        return double.tryParse(val.toString().replaceAll(',', '.').trim()) ??
            fallback;
      }
      return fallback;
    }

    bool parseBool(String key, bool fallback) {
      final list = body[key];
      if (list is List && list.isNotEmpty) {
        final val = list.first['value'];
        if (val is bool) return val;
        if (val is num) return val != 0;
        final raw = val.toString().trim().toLowerCase();
        if (raw == 'true' || raw == '1') return true;
        if (raw == 'false' || raw == '0') return false;
      }
      return fallback;
    }

    String parseString(String key, String fallback) {
      final list = body[key];
      if (list is List && list.isNotEmpty) {
        return list.first['value'].toString().trim();
      }
      return fallback;
    }

    final inFlow = parseDouble('flujo_entrada_Lmin', current.inputFlow);
    final outFlow = parseDouble('flujo_salida_Lmin', current.outputFlow);
    final diff = parseDouble('diferencia_Lmin', (inFlow - outFlow).abs());
    final pressure = parseDouble('presion_bar', current.systemPressure);
    final rfidUid = parseString('rfid_uid', current.lastRfidUid);
    final rfidAuth = parseBool('rfid_autorizado', current.isRfidAuthorized);
    final leakDetected =
        parseBool('fuga_detectada', current.status == SystemStatus.leakDetected);
    final mainOpen =
        parseBool('valvula_principal_abierta', current.isMainValveOpen);
    final emergOpen =
        parseBool('valvula_emergencia_abierta', current.isEmergencyValveOpen);

    return AquaLeakTelemetry(
      inputFlow: inFlow,
      outputFlow: outFlow,
      flowDifference: diff,
      systemPressure: pressure,
      isGatewayOnline: true,
      lastUpdate: formattedTime,
      isMainValveOpen: mainOpen,
      isEmergencyValveOpen: emergOpen,
      status: leakDetected ? SystemStatus.leakDetected : SystemStatus.normal,
      lastRfidUid: rfidUid,
      isRfidAuthorized: rfidAuth,
      flowBalanceStatus: current.flowBalanceStatus,
      microLeakStatus: current.microLeakStatus,
      operationalStability: current.operationalStability,
      maintenanceStatus: current.maintenanceStatus,
    );
  }

  /// Envía un comando RPC al ESP32 (setValvulaPrincipal, setValvulaEmergencia,
  /// emergenciaManual, modoAutomatico...). El ESP32 lo recibe por MQTT.
  Future<bool> sendCommand(String method, [dynamic params = true]) async {
    try {
      final uri = Uri.parse('$baseUrl/api/rpc/oneway/$deviceId');
      final response = await http
          .post(
            uri,
            headers: _headers,
            body: jsonEncode({'method': method, 'params': params}),
          )
          .timeout(const Duration(seconds: 6));
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }
}

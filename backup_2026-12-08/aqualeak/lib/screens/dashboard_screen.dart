import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/aqualeak_telemetry.dart';
import '../models/event_log.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../services/telemetry_db.dart';
import '../services/event_log_db.dart';
import '../screens/thingsboard_service.dart';
import 'ble_service.dart';
import '../widgets/metrics_section.dart';
import '../widgets/flow_chart_card.dart';
import '../widgets/history_tab.dart';
import 'auth_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  AquaLeakTelemetry _telemetry = AquaLeakTelemetry.initial();
  Timer? _streamTimer;

  // Pega aquí el Device ID (ThingsBoard > Devices > tu dispositivo > Copy device ID)
  // y tu API key de usuario (Perfil > Security > API keys).
  static const String _tbBaseUrl = 'https://thingsboard.cloud';
  static const String _tbDeviceId = 'dd958760-dc98-11f1-8cd9-6b9990469fa2';
  static const String _tbApiKey =
      'tb_UYLiiKgoG4XRJ-3HF1F3v__hwDlFedHriUUyGAA3HD6ojddQCoJqJEnhfX7j0KMTC95J9Z0c7WCXIqhthi6n9A';
  static const String _appVersion = 'v1.2.0 • SCADA Mobile';

  final ThingsBoardService _tbService = ThingsBoardService(
    baseUrl: _tbBaseUrl,
    deviceId: _tbDeviceId,
    apiKey: _tbApiKey,
  );

  // Respaldo por Bluetooth (BLE) cuando no hay internet.
  final BleService _ble = BleService();
  bool _usingBle = false;
  DateTime _lastTbTry = DateTime.fromMillisecondsSinceEpoch(0);

  double _maxAllowedFlow = 15.0;
  bool _isRefreshing = false;

  ChartTimeRange _chartRange = ChartTimeRange.last7d;
  List<TelemetryRecord> _chartRecords = [];

  final String _supportEmail = 'jorgemendez080402@gmail.com';
  final String _supportPhone = '+52 6351173056';

  // Bitácora: se guarda en el teléfono y se carga al abrir la app.
  final List<SystemEventLog> _eventLogs = [];

  // Seguimiento para generar eventos reales
  bool _hasBaseline = false;
  bool _prevMainOpen = true;
  bool _prevEmergOpen = false;
  bool _leakActive = false;
  DateTime? _leakStart;
  String? _leakLogId;
  String _lastCommandNote = '';
  DateTime _lastCommandAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    NotificationService.instance.init();
    _loadEventLogs();
    _loadAllowedFlow();
    _loadChartHistory();
    _syncTelemetryNow(showFeedback: false);
    _startTelemetryFeed();
  }

  @override
  void dispose() {
    _streamTimer?.cancel();
    _ble.disconnect();
    super.dispose();
  }

  Future<void> _loadAllowedFlow() async {
    final saved = await AuthService().getMaxAllowedFlow();
    if (!mounted) return;
    setState(() {
      _maxAllowedFlow = saved;
    });
  }

  Future<void> _loadChartHistory() async {
    Duration window;
    switch (_chartRange) {
      case ChartTimeRange.live:
        window = const Duration(minutes: 15);
        break;
      case ChartTimeRange.last24h:
        window = const Duration(hours: 24);
        break;
      case ChartTimeRange.last7d:
        window = const Duration(days: 7);
        break;
    }

    final data = await TelemetryDatabase.instance.getRecordsSince(window);
    if (!mounted) return;
    setState(() {
      _chartRecords = data;
    });
  }

  void _setOfflineState() {
    if (!mounted) return;
    setState(() {
      _telemetry = AquaLeakTelemetry(
        inputFlow: _telemetry.inputFlow,
        outputFlow: _telemetry.outputFlow,
        flowDifference: _telemetry.flowDifference,
        systemPressure: _telemetry.systemPressure,
        isGatewayOnline: false,
        lastUpdate: _telemetry.lastUpdate,
        isMainValveOpen: _telemetry.isMainValveOpen,
        isEmergencyValveOpen: _telemetry.isEmergencyValveOpen,
        status: _telemetry.status,
        lastRfidUid: _telemetry.lastRfidUid,
        isRfidAuthorized: _telemetry.isRfidAuthorized,
        flowBalanceStatus: _telemetry.flowBalanceStatus,
        microLeakStatus: _telemetry.microLeakStatus,
        operationalStability: _telemetry.operationalStability,
        maintenanceStatus: _telemetry.maintenanceStatus,
      );
    });
  }

  bool get _tbReady =>
      _tbDeviceId != 'TU_DEVICE_ID' && _tbApiKey != 'TU_API_KEY';

  /// Lee la telemetría: ThingsBoard primero; si no hay internet, Bluetooth.
  /// Estando en Bluetooth, reintenta internet solo cada 30 s para no frenar.
  Future<AquaLeakTelemetry?> _fetchTelemetry() async {
    final bool tryTbNow = _tbReady &&
        (!_usingBle ||
            DateTime.now().difference(_lastTbTry) > const Duration(seconds: 30));

    if (tryTbNow) {
      _lastTbTry = DateTime.now();
      try {
        final t = await _tbService.fetchLatestTelemetry(
          current: _telemetry,
          formattedTime: _currentTime(),
        );
        if (t != null) {
          _usingBle = false;
          return t;
        }
      } catch (_) {}
    }

    if (await _ble.ensureConnected()) {
      final b = _ble.toTelemetry(_telemetry, _currentTime());
      if (b != null) {
        _usingBle = true;
        return b;
      }
    }

    _usingBle = false;
    return null;
  }

  void _noteCommand(String note) {
    _lastCommandNote = note;
    _lastCommandAt = DateTime.now();
  }

  /// Envía un comando al ESP32 por el canal disponible (internet o Bluetooth).
  Future<bool> _sendCommand(String method, bool value) async {
    final order = (_usingBle || !_tbReady) ? ['ble', 'tb'] : ['tb', 'ble'];
    for (final via in order) {
      if (via == 'tb') {
        if (_tbReady && await _tbService.sendCommand(method, value)) {
          _noteCommand('Orden desde la app (Internet)');
          return true;
        }
      } else {
        if (await _ble.ensureConnected(cooldown: Duration.zero) &&
            await _ble.sendCommand(method, value)) {
          _noteCommand('Orden desde la app (Bluetooth)');
          return true;
        }
      }
    }
    return false;
  }

  Future<void> _syncTelemetryNow({bool showFeedback = true}) async {
    if (!mounted || _isRefreshing) return;

    setState(() => _isRefreshing = true);

    try {
      final fetched = await _fetchTelemetry();

      if (fetched == null || !mounted) {
        _setOfflineState();
        if (showFeedback && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sin internet ni Bluetooth (mostrando caché)',
              ),
            ),
          );
        }
        return;
      }

      final inFlow = fetched.inputFlow;
      final outFlow = fetched.outputFlow;
      final diff = fetched.flowDifference;
      final pressure = fetched.systemPressure;

      final double allowedDiffThreshold = (_maxAllowedFlow * 0.10).clamp(
        0.35,
        5.0,
      );
      final bool exceedsAllowedFlow = inFlow > _maxAllowedFlow;
      final bool hasPossibleLeak =
          fetched.status == SystemStatus.leakDetected ||
          diff > allowedDiffThreshold ||
          exceedsAllowedFlow;
      final bool hasNoFlow = inFlow <= 0.05 && outFlow <= 0.05;

      await _trackEvents(fetched, hasPossibleLeak, diff);

      if (hasPossibleLeak) {
        await NotificationService.instance.showPossibleLeakAlert(
          flowDiff: diff,
          pressure: pressure,
        );
      } else if (hasNoFlow) {
        await NotificationService.instance.showNoFlowAlert(
          isMainValveOpen: fetched.isMainValveOpen,
        );
      }

      await TelemetryDatabase.instance.insertRecord(
        TelemetryRecord(
          timestamp: DateTime.now().millisecondsSinceEpoch,
          inputFlow: double.parse(inFlow.toStringAsFixed(2)),
          outputFlow: double.parse(outFlow.toStringAsFixed(2)),
          flowDifference: double.parse(diff.toStringAsFixed(2)),
          systemPressure: pressure,
          isLeak: hasPossibleLeak,
        ),
      );

      await _loadChartHistory();

      if (!mounted) return;
      setState(() {
        _telemetry = AquaLeakTelemetry(
          inputFlow: inFlow,
          outputFlow: outFlow,
          flowDifference: diff,
          systemPressure: pressure,
          isGatewayOnline: true,
          lastUpdate: _currentTime(),
          isMainValveOpen: fetched.isMainValveOpen,
          isEmergencyValveOpen: fetched.isEmergencyValveOpen,
          status: hasPossibleLeak
              ? SystemStatus.leakDetected
              : SystemStatus.normal,
          lastRfidUid: fetched.lastRfidUid,
          isRfidAuthorized: fetched.isRfidAuthorized,
          flowBalanceStatus: hasPossibleLeak
              ? 'DESBALANCE CRÍTICO'
              : (hasNoFlow ? 'SIN CAUDAL' : 'EQUILIBRADO'),
          microLeakStatus: hasPossibleLeak ? 'FUGA CONFIRMADA' : 'VIGILANCIA',
          operationalStability: fetched.operationalStability,
          maintenanceStatus: fetched.maintenanceStatus,
        );
      });

      if (showFeedback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _usingBle
                  ? 'Telemetría recibida por Bluetooth'
                  : 'Telemetría sincronizada con ThingsBoard',
            ),
          ),
        );
      }
    } catch (_) {
      _setOfflineState();
      if (showFeedback && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error de red al consultar ThingsBoard'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  void _startTelemetryFeed() {
    _streamTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      await _syncTelemetryNow(showFeedback: false);
    });
  }

  void _deleteLogs(Set<String> ids) {
    setState(() {
      _eventLogs.removeWhere((log) => ids.contains(log.id));
    });
    EventLogDatabase.instance.deleteMany(ids).catchError((_) {});
  }

  Future<void> _loadEventLogs() async {
    try {
      final saved = await EventLogDatabase.instance.loadAll();
      if (!mounted) return;
      setState(() {
        final known = _eventLogs.map((e) => e.id).toSet();
        _eventLogs.addAll(saved.where((e) => !known.contains(e.id)));
      });
    } catch (_) {}
  }

  /// Crea un evento, lo muestra en la bitácora y lo guarda en el teléfono.
  Future<SystemEventLog> _addEvent({
    required String title,
    required String description,
    required String source,
    required String details,
    required EventCategory category,
    bool isCritical = false,
  }) async {
    final now = DateTime.now();
    final log = SystemEventLog(
      id: now.microsecondsSinceEpoch.toString(),
      title: title,
      description: description,
      date: _currentDate(),
      timestamp: _currentTime(),
      source: source,
      details: details,
      category: category,
      isCritical: isCritical,
      epochMs: now.millisecondsSinceEpoch,
    );
    if (mounted) setState(() => _eventLogs.insert(0, log));
    try {
      await EventLogDatabase.instance.save(log);
    } catch (_) {}
    return log;
  }

  String _fmtDuration(int s) {
    if (s < 60) return '$s s';
    final m = s ~/ 60;
    if (m < 60) return '$m min ${s % 60} s';
    return '${m ~/ 60} h ${m % 60} min';
  }

  /// Cuando la fuga termina, completa el registro con su duración.
  Future<void> _finishLeakEvent(int seconds) async {
    final id = _leakLogId;
    if (id == null) return;
    final idx = _eventLogs.indexWhere((e) => e.id == id);
    if (idx < 0) return;

    final updated = _eventLogs[idx].copyWith(
      durationSeconds: seconds,
      description: 'Fuga finalizada • duración de la alerta: ${_fmtDuration(seconds)}',
    );
    if (mounted) setState(() => _eventLogs[idx] = updated);
    try {
      await EventLogDatabase.instance.save(updated);
    } catch (_) {}
  }

  /// Compara la lectura nueva con la anterior y registra lo que cambió.
  Future<void> _trackEvents(
    AquaLeakTelemetry f,
    bool leak,
    double diff,
  ) async {
    final now = DateTime.now();

    final bool byApp =
        now.difference(_lastCommandAt) < const Duration(seconds: 20);
    final String origin = byApp
        ? _lastCommandNote
        : 'Cambio automático del ESP32 (fuga, tarjeta RFID o botón)';
    final String via = _usingBle ? 'Bluetooth' : 'ThingsBoard';
    final String params =
        'Presión: ${f.systemPressure.toStringAsFixed(2)} bar • '
        'Entrada: ${f.inputFlow.toStringAsFixed(2)} L/min • '
        'Salida: ${f.outputFlow.toStringAsFixed(2)} L/min • Vía: $via';

    // Válvulas (la primera lectura solo fija el estado inicial)
    if (!_hasBaseline) {
      _hasBaseline = true;
      _prevMainOpen = f.isMainValveOpen;
      _prevEmergOpen = f.isEmergencyValveOpen;
    } else {
      if (f.isMainValveOpen != _prevMainOpen) {
        _prevMainOpen = f.isMainValveOpen;
        await _addEvent(
          title: f.isMainValveOpen
              ? 'Válvula principal ABIERTA'
              : 'Válvula principal CERRADA',
          description: origin,
          source: byApp ? 'App móvil' : 'ESP32',
          details: params,
          category: EventCategory.valve,
        );
      }
      if (f.isEmergencyValveOpen != _prevEmergOpen) {
        _prevEmergOpen = f.isEmergencyValveOpen;
        await _addEvent(
          title: f.isEmergencyValveOpen
              ? 'Válvula de emergencia ABIERTA'
              : 'Válvula de emergencia CERRADA',
          description: origin,
          source: byApp ? 'App móvil' : 'ESP32',
          details: params,
          category: EventCategory.valve,
          isCritical: f.isEmergencyValveOpen,
        );
      }
    }

    // Fuga: inicio
    if (leak && !_leakActive) {
      _leakActive = true;
      _leakStart = now;
      final log = await _addEvent(
        title: 'FUGA DETECTADA',
        description:
            'Diferencia de ${diff.toStringAsFixed(2)} L/min entre entrada y salida',
        source: 'Sensores de flujo',
        details: params,
        category: EventCategory.leak,
        isCritical: true,
      );
      _leakLogId = log.id;
    }

    // Fuga: fin
    if (!leak && _leakActive) {
      final int secs = now.difference(_leakStart!).inSeconds;
      await _finishLeakEvent(secs);
      _leakActive = false;
      _leakLogId = null;
      _leakStart = null;
    }
  }

  Future<void> _confirmAndTriggerEmergency() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151E32),
        title: const Text(
          'Confirmar acción manual',
          style: TextStyle(color: Colors.white, fontSize: 17),
        ),
        content: const Text(
          'Se enviará la orden de emergencia manual al ESP32: cierra la válvula principal y abre la de emergencia.',
          style: TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final ok = await _sendCommand('emergenciaManual', true);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo enviar la orden al ESP32')),
      );
      return;
    }
    _simulateRfidTap();
    _syncTelemetryNow(showFeedback: false);
  }

  Future<void> _setValve(String method, bool open) async {
    HapticFeedback.selectionClick();
    final ok = await _sendCommand(method, open);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Orden enviada al ESP32' : 'No se pudo enviar la orden',
        ),
      ),
    );
    if (ok) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) _syncTelemetryNow(showFeedback: false);
    }
  }

  void _simulateRfidTap() {
    HapticFeedback.mediumImpact();
    final String uid = (_telemetry.lastRfidUid.isNotEmpty)
        ? _telemetry.lastRfidUid
        : '89:27:CD:E6';
    final String nowTime = _currentTime();

    setState(() {
      _telemetry = AquaLeakTelemetry(
        inputFlow: _telemetry.inputFlow,
        outputFlow: _telemetry.outputFlow,
        flowDifference: _telemetry.flowDifference,
        systemPressure: _telemetry.systemPressure,
        isGatewayOnline: _telemetry.isGatewayOnline,
        lastUpdate: nowTime,
        isMainValveOpen: _telemetry.isMainValveOpen,
        isEmergencyValveOpen: _telemetry.isEmergencyValveOpen,
        status: _telemetry.status,
        lastRfidUid: uid,
        isRfidAuthorized: true,
        flowBalanceStatus: _telemetry.flowBalanceStatus,
        microLeakStatus: _telemetry.microLeakStatus,
        operationalStability: _telemetry.operationalStability,
        maintenanceStatus: _telemetry.maintenanceStatus,
      );
    });

    _addEvent(
      title: 'Emergencia manual solicitada',
      description: 'Orden de emergencia enviada desde la app',
      source: 'App móvil',
      details: 'Se pidió cerrar la válvula principal y abrir la de emergencia.',
      category: EventCategory.valve,
      isCritical: true,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Estado de emergencia registrado')),
    );
  }

  void _copySystemReport() {
    final String report = [
      'AQUALEAK • REPORTE TÉCNICO (${_currentDate()} ${_currentTime()})',
      'Enlace ThingsBoard: ${_telemetry.isGatewayOnline ? "EN LÍNEA" : "SIN SEÑAL (CACHÉ)"}',
      'Última lectura: ${_telemetry.lastUpdate.isEmpty ? "--:--:--" : _telemetry.lastUpdate}',
      'Flujo entrada: ${_telemetry.inputFlow.toStringAsFixed(2)} L/min',
      'Flujo salida: ${_telemetry.outputFlow.toStringAsFixed(2)} L/min',
      'Diferencia: ${_telemetry.flowDifference.toStringAsFixed(2)} L/min',
      'Presión: ${_telemetry.systemPressure.toStringAsFixed(2)} bar',
      'Válvula principal: ${_telemetry.isMainValveOpen ? "ABIERTA" : "CERRADA"}',
      'Válvula emergencia: ${_telemetry.isEmergencyValveOpen ? "ABIERTA" : "CERRADA"}',
      'Último UID RFID: ${_telemetry.lastRfidUid.isEmpty ? "N/A" : _telemetry.lastRfidUid} (${_telemetry.isRfidAuthorized ? "AUTORIZADO" : "NO AUTORIZADO"})',
    ].join('\n');

    Clipboard.setData(ClipboardData(text: report));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Resumen técnico copiado al portapapeles')),
    );
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => AuthScreen(isRegisterMode: false)),
    );
  }

  String _currentDate() {
    final now = DateTime.now();
    return '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';
  }

  String _currentTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
  }

  Widget _buildLinkBanner() {
    final bool online = _telemetry.isGatewayOnline;
    final Color accent = online
        ? const Color(0xFF10B981)
        : const Color(0xFFF59E0B);
    final String title = online
        ? 'Gateway en línea'
        : 'Sin señal • Mostrando caché local';
    final String subtitle = _telemetry.lastUpdate.isEmpty
        ? 'Esperando primera lectura...'
        : 'Última lectura: ${_telemetry.lastUpdate}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF151E32),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(online ? Icons.wifi : Icons.wifi_off, color: accent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Actualizar ahora',
            onPressed: _isRefreshing
                ? null
                : () => _syncTelemetryNow(showFeedback: true),
            icon: _isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh, color: Colors.cyanAccent, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildActuatorsCard() {
    final String uid = _telemetry.lastRfidUid.isEmpty
        ? 'Sin lectura'
        : _telemetry.lastRfidUid;

    return Card(
      color: const Color(0xFF151E32),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Válvulas y Control RFID',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                TextButton.icon(
                  onPressed: _copySystemReport,
                  icon: const Icon(
                    Icons.copy,
                    size: 15,
                    color: Colors.cyanAccent,
                  ),
                  label: const Text(
                    'Copiar reporte',
                    style: TextStyle(color: Colors.cyanAccent, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _statusPill(
                    label: 'Válvula principal',
                    value: _telemetry.isMainValveOpen ? 'ABIERTA' : 'CERRADA',
                    active: _telemetry.isMainValveOpen,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _statusPill(
                    label: 'Emergencia',
                    value: _telemetry.isEmergencyValveOpen
                        ? 'ABIERTA'
                        : 'CERRADA',
                    active: _telemetry.isEmergencyValveOpen,
                  ),
                ),
              ],
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Abrir válvula principal',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              value: _telemetry.isMainValveOpen,
              onChanged: (v) => _setValve('setValvulaPrincipal', v),
            ),
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Abrir válvula de emergencia',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              value: _telemetry.isEmergencyValveOpen,
              onChanged: (v) => _setValve('setValvulaEmergencia', v),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.nfc, color: Colors.cyanAccent, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Último UID: $uid',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                Text(
                  _telemetry.isRfidAuthorized ? 'AUTORIZADO' : 'NO AUTORIZADO',
                  style: TextStyle(
                    color: _telemetry.isRfidAuthorized
                        ? const Color(0xFF10B981)
                        : Colors.white54,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusPill({
    required String label,
    required String value,
    required bool active,
  }) {
    final Color color = active ? const Color(0xFF38BDF8) : Colors.white54;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTab() {
    final bool isLeak = _telemetry.status == SystemStatus.leakDetected;

    switch (_selectedIndex) {
      case 0:
        return RefreshIndicator(
          onRefresh: () => _syncTelemetryNow(showFeedback: true),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildLinkBanner(),
                const SizedBox(height: 12),
                MetricsSection(data: _telemetry),
                const SizedBox(height: 16),
                FlowChartCard(
                  records: _chartRecords,
                  selectedRange: _chartRange,
                  onRangeChanged: (newRange) {
                    setState(() => _chartRange = newRange);
                    _loadChartHistory();
                  },
                  isLeak: isLeak,
                ),
                const SizedBox(height: 14),
                _buildActuatorsCard(),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _confirmAndTriggerEmergency,
                    icon: const Icon(Icons.nfc),
                    label: const Text('Estado de emergencia manual'),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );

      case 1:
        return HistoryTab(logs: _eventLogs, onDeleteLogs: _deleteLogs);

      case 2:
      default:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Ayuda rápida y diagnóstico',
              style: TextStyle(
                color: Colors.cyanAccent,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              '• Desliza hacia abajo o usa el botón de actualizar en Monitor para forzar consulta a ThingsBoard.\n'
              '• Si aparece "Sin señal", se conservan los últimos valores locales hasta recuperar enlace.\n'
              '• Usa Bitácora para revisar eventos RFID, válvulas y alertas del sistema.',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 13,
                height: 1.45,
              ),
            ),
            const Divider(color: Colors.white12, height: 24),
            const Text(
              'Información del sistema',
              style: TextStyle(
                color: Colors.cyanAccent,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.cloud_outlined, color: Colors.white70),
              title: Text(
                'Plataforma IoT y versión',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              subtitle: Text(
                '$_tbBaseUrl • $_appVersion',
                style: TextStyle(color: Colors.white70),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.email_outlined, color: Colors.white70),
              title: const Text(
                'Correo de contacto',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              subtitle: Text(
                _supportEmail,
                style: const TextStyle(color: Colors.white70),
              ),
              trailing: IconButton(
                icon: const Icon(
                  Icons.copy,
                  color: Colors.cyanAccent,
                  size: 18,
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _supportEmail));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Correo copiado')),
                  );
                },
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_outlined, color: Colors.white70),
              title: const Text(
                'Teléfono de soporte',
                style: TextStyle(color: Colors.white, fontSize: 13),
              ),
              subtitle: Text(
                _supportPhone,
                style: const TextStyle(color: Colors.white70),
              ),
              trailing: IconButton(
                icon: const Icon(
                  Icons.copy,
                  color: Colors.cyanAccent,
                  size: 18,
                ),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: _supportPhone));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Teléfono copiado')),
                  );
                },
              ),
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'AQUALEAK',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                letterSpacing: 1.1,
              ),
            ),
            Text(
              'Monitoreo Inteligente de Agua',
              style: TextStyle(fontSize: 11, color: Colors.white60),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Colors.white70),
            color: const Color(0xFF151E32),
            onSelected: (value) async {
              if (value == 'logout') {
                await _logout();
              } else if (value == 'copy_report') {
                _copySystemReport();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem<String>(
                value: 'copy_report',
                child: Row(
                  children: [
                    Icon(Icons.content_copy, color: Colors.white70, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Copiar reporte',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.white70, size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Cerrar sesión',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _buildCurrentTab(),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFF0F172A),
        selectedItemColor: const Color(0xFF3B82F6),
        unselectedItemColor: Colors.white54,
        currentIndex: _selectedIndex.clamp(0, 2),
        onTap: (index) => setState(() => _selectedIndex = index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard),
            label: 'Monitor',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Bitácora'),
          BottomNavigationBarItem(
            icon: Icon(Icons.help_outline),
            label: 'Ayuda',
          ),
        ],
      ),
    );
  }
}

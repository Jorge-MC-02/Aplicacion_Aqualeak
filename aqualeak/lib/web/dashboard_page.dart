import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'api_client.dart';
import 'models.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _api = ApiClient.instance;
  List<DeviceItem> _devices = [];
  DeviceItem? _device;
  Telemetry? _tel;
  String? _error;
  bool _loadingDevices = true;
  bool _busy = false;
  Timer? _timer;
  final List<double> _in = [];
  final List<double> _out = [];

  @override
  void initState() {
    super.initState();
    _loadDevices();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadDevices() async {
    try {
      final list = await _api.devices();
      if (!mounted) return;
      setState(() {
        _devices = list;
        _device = list.isEmpty ? null : list.first;
        _loadingDevices = false;
      });
      if (_device != null) _startPolling();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loadingDevices = false;
        });
      }
    }
  }

  void _startPolling() {
    _timer?.cancel();
    _in.clear();
    _out.clear();
    _tel = null;
    _fetch();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _fetch());
  }

  Future<void> _fetch() async {
    final d = _device;
    if (d == null) return;
    try {
      final t = await _api.telemetry(d.id);
      if (!mounted || _device?.id != d.id) return;
      setState(() {
        _tel = t;
        _error = null;
        _in.add(t.flujoEntrada ?? 0);
        _out.add(t.flujoSalida ?? 0);
        if (_in.length > 40) {
          _in.removeAt(0);
          _out.removeAt(0);
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send(String method, bool value) async {
    final d = _device;
    if (d == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _api.command(d.id, method, value);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Comando enviado al dispositivo')));
      }
      await Future<void>.delayed(const Duration(seconds: 2));
      await _fetch();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmEmergency() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Emergencia manual'),
        content: const Text(
            'Se abrirá la válvula de emergencia y se cerrará la principal. ¿Continuar?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Activar')),
        ],
      ),
    );
    if (ok == true) _send('emergenciaManual', true);
  }

  Color _stateColor(String estado) {
    switch (estado) {
      case 'NORMAL':
        return const Color(0xFF10B981);
      case 'FUGA':
        return const Color(0xFFEF4444);
      case 'EMERGENCIA_MANUAL':
        return const Color(0xFFF59E0B);
      case 'MANUAL':
        return const Color(0xFF8B5CF6);
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingDevices) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_devices.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
              _error ??
                  'Aún no tienes dispositivos. Crea uno en la sección "Dispositivos" y pega el ID de ThingsBoard.',
              textAlign: TextAlign.center),
        ),
      );
    }
    final t = _tel;
    final hasTb = _device?.tbDeviceId != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Text('Dispositivo:  '),
                  Flexible(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      value: _device?.id,
                      items: [
                        for (final d in _devices)
                          DropdownMenuItem(
                              value: d.id,
                              child: Text(d.ownerName == null
                                  ? d.name
                                  : '${d.name} (${d.ownerName})')),
                      ],
                      onChanged: (id) {
                        setState(() =>
                            _device = _devices.firstWhere((d) => d.id == id));
                        _startPolling();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!hasTb)
                _msg('Este dispositivo no tiene ID de ThingsBoard. Edítalo en "Dispositivos".',
                    Colors.orange),
              if (_error != null) _msg(_error!, Colors.redAccent),
              if (t != null) ...[
                _statusBanner(t),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _metric('Flujo de entrada', t.flujoEntrada, 'L/min',
                        Icons.arrow_downward),
                    _metric('Flujo de salida', t.flujoSalida, 'L/min',
                        Icons.arrow_upward),
                    _metric('Diferencia', t.diferencia, 'L/min',
                        Icons.compare_arrows),
                    _metric('Presión', t.presionBar, 'bar', Icons.speed),
                  ],
                ),
                const SizedBox(height: 12),
                _controls(t),
                const SizedBox(height: 12),
                _chart(),
              ] else if (hasTb && _error == null)
                const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator())),
            ],
          ),
        ),
      ),
    );
  }

  Widget _msg(String text, Color color) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          border: Border.all(color: color),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text),
      );

  Widget _statusBanner(Telemetry t) {
    final c = _stateColor(t.estado);
    return Card(
      color: c.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
          side: BorderSide(color: c), borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(t.fuga ? Icons.warning_amber_rounded : Icons.check_circle,
                color: c, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.fuga ? 'FUGA DETECTADA' : 'Estado: ${t.estado}',
                      style: TextStyle(
                          fontSize: 20, fontWeight: FontWeight.bold, color: c)),
                  Text(t.fuga
                      ? 'La válvula principal se cerró y la de emergencia está abierta.'
                      : 'Actualización automática cada 5 segundos.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, double? v, String unit, IconData icon) {
    return SizedBox(
      width: 250,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(color: Colors.white70)),
                    Text(v == null ? '--' : '${v.toStringAsFixed(2)} $unit',
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls(Telemetry t) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Control de válvulas',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SwitchListTile(
              title: const Text('Válvula principal'),
              subtitle: Text(t.valvulaPrincipal ? 'Abierta' : 'Cerrada'),
              value: t.valvulaPrincipal,
              onChanged:
                  _busy ? null : (v) => _send('setValvulaPrincipal', v),
            ),
            SwitchListTile(
              title: const Text('Válvula de emergencia'),
              subtitle: Text(t.valvulaEmergencia ? 'Abierta' : 'Cerrada'),
              value: t.valvulaEmergencia,
              onChanged:
                  _busy ? null : (v) => _send('setValvulaEmergencia', v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFEF4444)),
                  onPressed: _busy ? null : _confirmEmergency,
                  icon: const Icon(Icons.emergency),
                  label: const Text('Emergencia manual'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      _busy ? null : () => _send('modoAutomatico', true),
                  icon: const Icon(Icons.autorenew),
                  label: const Text('Volver a modo automático'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _chart() {
    List<FlSpot> spots(List<double> l) =>
        [for (var i = 0; i < l.length; i++) FlSpot(i.toDouble(), l[i])];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Flujo en tiempo real (L/min)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Row(children: const [
              Icon(Icons.circle, size: 10, color: Color(0xFF3B82F6)),
              Text('  Entrada     '),
              Icon(Icons.circle, size: 10, color: Color(0xFF10B981)),
              Text('  Salida'),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              height: 220,
              child: _in.length < 2
                  ? const Center(child: Text('Recopilando datos...'))
                  : LineChart(
                      LineChartData(
                        minY: 0,
                        gridData: const FlGridData(show: true),
                        borderData: FlBorderData(show: false),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          rightTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                          bottomTitles: AxisTitles(
                              sideTitles: SideTitles(showTitles: false)),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots(_in),
                            color: const Color(0xFF3B82F6),
                            barWidth: 3,
                            dotData: const FlDotData(show: false),
                          ),
                          LineChartBarData(
                            spots: spots(_out),
                            color: const Color(0xFF10B981),
                            barWidth: 3,
                            dotData: const FlDotData(show: false),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

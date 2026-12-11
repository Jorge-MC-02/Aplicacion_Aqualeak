import 'package:flutter/material.dart';

import 'api_client.dart';
import 'models.dart';
import 'validators.dart';

const _kinds = ['fuga', 'valvula', 'emergencia', 'nota'];
const _severities = ['info', 'warning', 'critical'];

String _kindLabel(String k) {
  switch (k) {
    case 'fuga':
      return 'Fuga';
    case 'valvula':
      return 'Válvula';
    case 'emergencia':
      return 'Emergencia';
    default:
      return 'Nota';
  }
}

String _sevLabel(String s) {
  switch (s) {
    case 'critical':
      return 'Crítica';
    case 'warning':
      return 'Advertencia';
    default:
      return 'Informativa';
  }
}

Color _sevColor(String s) {
  switch (s) {
    case 'critical':
      return const Color(0xFFEF4444);
    case 'warning':
      return const Color(0xFFF59E0B);
    default:
      return const Color(0xFF3B82F6);
  }
}

class EventsPage extends StatefulWidget {
  final AppUser user;
  const EventsPage({super.key, required this.user});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  final _api = ApiClient.instance;
  List<EventItem> _items = [];
  List<DeviceItem> _devices = [];
  int? _deviceFilter;
  String? _kindFilter;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      _devices = await _api.devices();
    } on ApiException catch (_) {}
    await _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final l = await _api.events(deviceId: _deviceFilter, kind: _kindFilter);
      if (mounted) {
        setState(() {
          _items = l;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _edit([EventItem? e]) async {
    if (_devices.isEmpty) {
      _toast('Primero crea un dispositivo');
      return;
    }
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EventDialog(event: e, devices: _devices),
    );
    if (saved == true) {
      _toast(e == null ? 'Evento registrado' : 'Evento actualizado');
      _load();
    }
  }

  Future<void> _delete(EventItem e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar evento'),
        content: Text('¿Eliminar "${e.title}"?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.deleteEvent(e.id);
      _toast('Evento eliminado');
      _load();
    } on ApiException catch (ex) {
      _toast(ex.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Agregar nota'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<int?>(
                    initialValue: _deviceFilter,
                    decoration: const InputDecoration(
                        labelText: 'Dispositivo', isDense: true),
                    items: [
                      const DropdownMenuItem<int?>(
                          value: null, child: Text('Todos')),
                      for (final d in _devices)
                        DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
                    ],
                    onChanged: (v) {
                      _deviceFilter = v;
                      _load();
                    },
                  ),
                ),
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _kindFilter,
                    decoration:
                        const InputDecoration(labelText: 'Tipo', isDense: true),
                    items: [
                      const DropdownMenuItem<String?>(
                          value: null, child: Text('Todos')),
                      for (final k in _kinds)
                        DropdownMenuItem<String?>(
                            value: k, child: Text(_kindLabel(k))),
                    ],
                    onChanged: (v) {
                      _kindFilter = v;
                      _load();
                    },
                  ),
                ),
                IconButton(
                    tooltip: 'Actualizar',
                    onPressed: _load,
                    icon: const Icon(Icons.refresh)),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text(_error!))
                    : _items.isEmpty
                        ? const Center(child: Text('Sin eventos registrados.'))
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                            itemCount: _items.length,
                            itemBuilder: (c, i) => _tile(_items[i]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _tile(EventItem e) {
    final color = _sevColor(e.severity);
    final canEdit = widget.user.isAdmin || e.source == 'manual';
    final lines = <String>[
      '${fmtDate(e.startedAt)} · ${e.deviceName ?? "Dispositivo ${e.deviceId}"}',
      if (e.durationS != null) 'Duración: ${fmtDuration(e.durationS)}',
      if (e.description != null && e.description!.isNotEmpty) e.description!,
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Card(
          child: ListTile(
            leading: Icon(
                e.kind == 'fuga'
                    ? Icons.water_damage
                    : e.kind == 'nota'
                        ? Icons.sticky_note_2
                        : e.kind == 'emergencia'
                            ? Icons.emergency
                            : Icons.tune,
                color: color),
            title: Text(e.title),
            subtitle: Text(lines.join('\n')),
            isThreeLine: lines.length > 2,
            trailing: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                Chip(
                  label: Text(
                      '${_kindLabel(e.kind)} · ${e.source == 'auto' ? 'auto' : 'manual'}',
                      style: const TextStyle(fontSize: 11)),
                  visualDensity: VisualDensity.compact,
                ),
                if (canEdit) ...[
                  IconButton(
                      tooltip: 'Editar',
                      icon: const Icon(Icons.edit),
                      onPressed: () => _edit(e)),
                  IconButton(
                      tooltip: 'Eliminar',
                      icon: const Icon(Icons.delete),
                      onPressed: () => _delete(e)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventDialog extends StatefulWidget {
  final EventItem? event;
  final List<DeviceItem> devices;
  const _EventDialog({required this.event, required this.devices});

  @override
  State<_EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<_EventDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.event?.title ?? '');
  late final _desc =
      TextEditingController(text: widget.event?.description ?? '');
  late int _deviceId = widget.event?.deviceId ?? widget.devices.first.id;
  late String _kind = widget.event?.kind ?? 'nota';
  late String _severity = widget.event?.severity ?? 'info';
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final desc = _desc.text.trim();
    try {
      if (widget.event == null) {
        await ApiClient.instance.createEvent({
          'device_id': _deviceId,
          'kind': _kind,
          'title': _title.text.trim(),
          'description': desc.isEmpty ? null : desc,
          'severity': _severity,
        });
      } else {
        await ApiClient.instance.updateEvent(widget.event!.id, {
          'kind': _kind,
          'title': _title.text.trim(),
          'description': desc.isEmpty ? null : desc,
          'severity': _severity,
        });
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.event == null ? 'Nuevo evento' : 'Editar evento'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_error!,
                        style: const TextStyle(color: Colors.redAccent)),
                  ),
                if (widget.event == null)
                  DropdownButtonFormField<int>(
                    initialValue: _deviceId,
                    decoration: const InputDecoration(labelText: 'Dispositivo'),
                    items: [
                      for (final d in widget.devices)
                        DropdownMenuItem(value: d.id, child: Text(d.name)),
                    ],
                    onChanged: (v) => setState(() => _deviceId = v ?? _deviceId),
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(labelText: 'Título'),
                  validator: (v) => vRequired(v, 'El título', min: 3, max: 120),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _desc,
                  maxLines: 3,
                  decoration:
                      const InputDecoration(labelText: 'Descripción (opcional)'),
                  validator: (v) =>
                      (v ?? '').length > 1000 ? 'Máximo 1000 caracteres' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _kind,
                  decoration: const InputDecoration(labelText: 'Tipo'),
                  items: [
                    for (final k in _kinds)
                      DropdownMenuItem(value: k, child: Text(_kindLabel(k))),
                  ],
                  onChanged: (v) => setState(() => _kind = v ?? _kind),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _severity,
                  decoration: const InputDecoration(labelText: 'Severidad'),
                  items: [
                    for (final s in _severities)
                      DropdownMenuItem(value: s, child: Text(_sevLabel(s))),
                  ],
                  onChanged: (v) => setState(() => _severity = v ?? _severity),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: _saving ? null : _save, child: const Text('Guardar')),
      ],
    );
  }
}

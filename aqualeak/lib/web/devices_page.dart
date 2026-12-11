import 'package:flutter/material.dart';

import 'api_client.dart';
import 'models.dart';
import 'validators.dart';

class DevicesPage extends StatefulWidget {
  final AppUser user;
  const DevicesPage({super.key, required this.user});

  @override
  State<DevicesPage> createState() => _DevicesPageState();
}

class _DevicesPageState extends State<DevicesPage> {
  final _api = ApiClient.instance;
  List<DeviceItem> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final l = await _api.devices();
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

  Future<void> _edit([DeviceItem? d]) async {
    List<AppUser> users = [];
    if (widget.user.isAdmin) {
      try {
        users = await _api.adminUsers();
      } on ApiException catch (_) {}
    }
    if (!mounted) return;
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _DeviceDialog(device: d, users: users, me: widget.user),
    );
    if (saved == true) {
      _toast(d == null ? 'Dispositivo creado' : 'Dispositivo actualizado');
      _load();
    }
  }

  Future<void> _delete(DeviceItem d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar dispositivo'),
        content: Text(
            '¿Eliminar "${d.name}"? También se borrará su bitácora y su historial de comandos.'),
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
      await _api.deleteDevice(d.id);
      _toast('Dispositivo eliminado');
      _load();
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo dispositivo'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : _items.isEmpty
                  ? const Center(child: Text('No hay dispositivos todavía.'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        itemCount: _items.length,
                        itemBuilder: (c, i) {
                          final d = _items[i];
                          return Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 900),
                              child: Card(
                                child: ListTile(
                                  leading: const Icon(Icons.memory),
                                  title: Text(d.name),
                                  subtitle: Text([
                                    if (d.location != null) d.location!,
                                    if (widget.user.isAdmin &&
                                        d.ownerName != null)
                                      'Dueño: ${d.ownerName}',
                                    d.tbDeviceId == null
                                        ? 'Sin ID de ThingsBoard'
                                        : 'ThingsBoard: ${d.tbDeviceId!.substring(0, 8)}…',
                                    if (d.lastState != null)
                                      'Estado: ${d.lastState}',
                                  ].join(' · ')),
                                  isThreeLine: false,
                                  trailing: Wrap(
                                    children: [
                                      IconButton(
                                          tooltip: 'Editar',
                                          icon: const Icon(Icons.edit),
                                          onPressed: () => _edit(d)),
                                      IconButton(
                                          tooltip: 'Eliminar',
                                          icon: const Icon(Icons.delete),
                                          onPressed: () => _delete(d)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

class _DeviceDialog extends StatefulWidget {
  final DeviceItem? device;
  final List<AppUser> users;
  final AppUser me;
  const _DeviceDialog(
      {required this.device, required this.users, required this.me});

  @override
  State<_DeviceDialog> createState() => _DeviceDialogState();
}

class _DeviceDialogState extends State<_DeviceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.device?.name ?? '');
  late final _loc = TextEditingController(text: widget.device?.location ?? '');
  late final _tb = TextEditingController(text: widget.device?.tbDeviceId ?? '');
  int? _owner;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _owner = widget.device?.ownerId ?? widget.me.id;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'location': _loc.text.trim().isEmpty ? null : _loc.text.trim(),
    };
    if (_tb.text.trim().isNotEmpty) data['tb_device_id'] = _tb.text.trim();
    if (widget.me.isAdmin && _owner != null) data['owner_id'] = _owner;
    try {
      if (widget.device == null) {
        await ApiClient.instance.createDevice(data);
      } else {
        await ApiClient.instance.updateDevice(widget.device!.id, data);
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
      title: Text(widget.device == null ? 'Nuevo dispositivo' : 'Editar dispositivo'),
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
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  validator: (v) => vRequired(v, 'El nombre', min: 2, max: 80),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _loc,
                  decoration: const InputDecoration(labelText: 'Ubicación (opcional)'),
                  validator: (v) =>
                      (v ?? '').length > 120 ? 'Máximo 120 caracteres' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _tb,
                  decoration: const InputDecoration(
                      labelText: 'ID del dispositivo en ThingsBoard (UUID)'),
                  validator: vUuidOptional,
                ),
                if (widget.me.isAdmin && widget.users.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _owner,
                    decoration: const InputDecoration(labelText: 'Propietario'),
                    items: [
                      for (final u in widget.users)
                        DropdownMenuItem(
                            value: u.id, child: Text('${u.name} (${u.email})')),
                    ],
                    onChanged: (v) => setState(() => _owner = v),
                  ),
                ],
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

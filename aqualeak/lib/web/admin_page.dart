import 'package:flutter/material.dart';

import 'api_client.dart';
import 'models.dart';
import 'validators.dart';

/// Panel de administrador: usuarios, roles y resumen del sistema.
/// (Los dispositivos y eventos de TODOS los usuarios se gestionan en sus
/// secciones, donde el administrador ve y edita todo.)
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _api = ApiClient.instance;
  List<AppUser> _users = [];
  Map<String, dynamic> _stats = {};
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
      final u = await _api.adminUsers();
      final s = await _api.adminStats();
      if (mounted) {
        setState(() {
          _users = u;
          _stats = s;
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

  Future<void> _update(AppUser u, Map<String, dynamic> data, String ok) async {
    try {
      await _api.adminUpdateUser(u.id, data);
      _toast(ok);
      _load();
    } on ApiException catch (e) {
      _toast(e.message);
      _load();
    }
  }

  Future<void> _delete(AppUser u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Eliminar usuario'),
        content: Text('¿Eliminar a ${u.name} (${u.email})?'),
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
      await _api.adminDeleteUser(u.id);
      _toast('Usuario eliminado');
      _load();
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _resetPassword(AppUser u) async {
    final pass = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(name: u.name),
    );
    if (pass != null) _update(u, {'password': pass}, 'Contraseña actualizada');
  }

  Future<void> _create() async {
    final saved = await showDialog<bool>(
        context: context, builder: (_) => const _NewUserDialog());
    if (saved == true) {
      _toast('Usuario creado');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = _api.authState.value;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo usuario'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Resumen del sistema',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              Wrap(spacing: 8, runSpacing: 8, children: [
                                _chip('Usuarios', _stats['users']),
                                _chip('Administradores', _stats['admins']),
                                _chip('Dispositivos', _stats['devices']),
                                _chip('Eventos', _stats['events']),
                                _chip('Fugas', _stats['leaks']),
                                _chip('Comandos', _stats['commands']),
                              ]),
                              const SizedBox(height: 20),
                              const Text('Usuarios y roles',
                                  style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              for (final u in _users) _userCard(u, me),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _chip(String label, dynamic v) => Chip(label: Text('$label: ${v ?? 0}'));

  Widget _userCard(AppUser u, AppUser? me) {
    final isMe = me != null && me.id == u.id;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 260,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${u.name}${isMe ? "  (tú)" : ""}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(u.email, style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            DropdownButton<String>(
              value: u.role,
              items: const [
                DropdownMenuItem(value: 'user', child: Text('Usuario')),
                DropdownMenuItem(value: 'admin', child: Text('Administrador')),
              ],
              onChanged: (v) {
                if (v != null && v != u.role) {
                  _update(u, {'role': v}, 'Rol actualizado');
                }
              },
            ),
            Row(mainAxisSize: MainAxisSize.min, children: [
              Switch(
                value: u.isActive,
                onChanged: (v) => _update(
                    u, {'is_active': v}, v ? 'Usuario activado' : 'Usuario desactivado'),
              ),
              Text(u.isActive ? 'Activo' : 'Inactivo'),
            ]),
            IconButton(
                tooltip: 'Cambiar contraseña',
                icon: const Icon(Icons.key),
                onPressed: () => _resetPassword(u)),
            IconButton(
                tooltip: 'Eliminar',
                icon: const Icon(Icons.delete),
                onPressed: isMe ? null : () => _delete(u)),
          ],
        ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  final String name;
  const _PasswordDialog({required this.name});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _pass = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Nueva contraseña para ${widget.name}'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _pass,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Nueva contraseña'),
          validator: vPassword,
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(
            onPressed: () {
              if (_formKey.currentState!.validate()) {
                Navigator.pop(context, _pass.text);
              }
            },
            child: const Text('Guardar')),
      ],
    );
  }
}

class _NewUserDialog extends StatefulWidget {
  const _NewUserDialog();

  @override
  State<_NewUserDialog> createState() => _NewUserDialogState();
}

class _NewUserDialogState extends State<_NewUserDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  String _role = 'user';
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ApiClient.instance.adminCreateUser({
        'name': _name.text.trim(),
        'email': _email.text.trim().toLowerCase(),
        'password': _pass.text,
        'role': _role,
      });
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
      title: const Text('Nuevo usuario'),
      content: SizedBox(
        width: 400,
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
                  controller: _email,
                  decoration: const InputDecoration(labelText: 'Correo'),
                  validator: vEmail,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _pass,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'Contraseña'),
                  validator: vPassword,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  decoration: const InputDecoration(labelText: 'Rol'),
                  items: const [
                    DropdownMenuItem(value: 'user', child: Text('Usuario')),
                    DropdownMenuItem(
                        value: 'admin', child: Text('Administrador')),
                  ],
                  onChanged: (v) => setState(() => _role = v ?? _role),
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
            onPressed: _saving ? null : _save, child: const Text('Crear')),
      ],
    );
  }
}

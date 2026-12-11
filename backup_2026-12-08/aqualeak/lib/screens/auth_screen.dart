import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'dashboard_screen.dart';

class AuthScreen extends StatefulWidget {
  final bool isRegisterMode;

  const AuthScreen({
    super.key,
    required this.isRegisterMode,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _adminPasswordCtrl = TextEditingController();

  final _authService = AuthService();

  bool _isRegisterMode = false;
  bool _hasPrimaryUser = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureAdminPassword = true;

  @override
  void initState() {
    super.initState();
    _isRegisterMode = widget.isRegisterMode;
    _checkPrimaryUser();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _adminPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkPrimaryUser() async {
    final hasFirst = await _authService.hasPrimaryUser();
    if (!mounted) return;
    setState(() {
      _hasPrimaryUser = hasFirst;
    });
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF1D4ED8),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final name = _nameCtrl.text.trim();
    final adminPassword = _adminPasswordCtrl.text;

    bool ok = false;

    if (_isRegisterMode) {
      ok = await _authService.registerUser(
        name: name,
        email: email,
        password: password,
        adminPassword: _hasPrimaryUser ? adminPassword : null,
      );
    } else {
      ok = await _authService.login(
        email: email,
        password: password,
      );
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!ok) {
      final errorMsg = _isRegisterMode
          ? (_hasPrimaryUser
              ? 'Contraseña del admin principal incorrecta'
              : 'No se pudo completar el registro')
          : 'Correo o contraseña incorrectos';
      _showMessage(errorMsg, isError: true);
      return;
    }

    await _checkPrimaryUser();
    if (!mounted) return;

    _showMessage(_isRegisterMode ? 'Cuenta registrada correctamente' : 'Sesión iniciada');
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const DashboardScreen()),
    );
  }

  void _toggleMode() {
    setState(() {
      _isRegisterMode = !_isRegisterMode;
      _adminPasswordCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool needsAdminApproval = _isRegisterMode && _hasPrimaryUser;

    return Scaffold(
      backgroundColor: const Color(0xFF0B1220),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                color: const Color(0xFF151E32),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(
                          Icons.water_drop,
                          color: Colors.cyanAccent,
                          size: 42,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'AQUALEAK',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isRegisterMode
                              ? (needsAdminApproval
                                  ? 'Registro de cuenta secundaria'
                                  : 'Registro de administrador principal')
                              : 'Iniciar sesión',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        if (_isRegisterMode) ...[
                          TextFormField(
                            controller: _nameCtrl,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Nombre completo',
                              prefixIcon: Icon(Icons.person_outline, color: Colors.white70),
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Ingresa tu nombre';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: Colors.white),
                          decoration: const InputDecoration(
                            labelText: 'Correo electrónico',
                            prefixIcon: Icon(Icons.email_outlined, color: Colors.white70),
                          ),
                          validator: (val) {
                            final text = val?.trim() ?? '';
                            if (text.isEmpty || !text.contains('@')) {
                              return 'Ingresa un correo válido';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: const Icon(Icons.lock_outline, color: Colors.white70),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscurePassword ? Icons.visibility : Icons.visibility_off,
                                color: Colors.white70,
                              ),
                              onPressed: () {
                                setState(() => _obscurePassword = !_obscurePassword);
                              },
                            ),
                          ),
                          validator: (val) {
                            if (val == null || val.length < 4) {
                              return 'Mínimo 4 caracteres';
                            }
                            return null;
                          },
                        ),
                        if (needsAdminApproval) ...[
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _adminPasswordCtrl,
                            obscureText: _obscureAdminPassword,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              labelText: 'Contraseña del admin principal',
                              prefixIcon: const Icon(
                                Icons.admin_panel_settings_outlined,
                                color: Colors.cyanAccent,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscureAdminPassword ? Icons.visibility : Icons.visibility_off,
                                  color: Colors.white70,
                                ),
                                onPressed: () {
                                  setState(() => _obscureAdminPassword = !_obscureAdminPassword);
                                },
                              ),
                            ),
                            validator: (val) {
                              if (val == null || val.isEmpty) {
                                return 'Requerida para crear cuentas secundarias';
                              }
                              return null;
                            },
                          ),
                        ],
                        const SizedBox(height: 20),
                        ElevatedButton(
                          onPressed: _isLoading ? null : _submit,
                          child: Text(
                            _isLoading
                                ? 'Procesando...'
                                : (_isRegisterMode ? 'Registrar cuenta' : 'Entrar'),
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: _isLoading ? null : _toggleMode,
                          child: Text(
                            _isRegisterMode
                                ? '¿Ya tienes cuenta? Inicia sesión'
                                : 'Crear cuenta nueva',
                            style: const TextStyle(color: Colors.cyanAccent),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
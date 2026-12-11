// Validaciones visuales de formularios (el servidor valida de nuevo).

String? vRequired(String? v, String label, {int min = 1, int max = 200}) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return '$label es obligatorio';
  if (t.length < min) return '$label debe tener al menos $min caracteres';
  if (t.length > max) return '$label no puede pasar de $max caracteres';
  return null;
}

String? vEmail(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return 'El correo es obligatorio';
  final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(t);
  return ok ? null : 'Escribe un correo válido';
}

String? vPassword(String? v) {
  final t = v ?? '';
  if (t.isEmpty) return 'La contraseña es obligatoria';
  if (t.length < 8) return 'Mínimo 8 caracteres';
  if (t.length > 72) return 'Máximo 72 caracteres';
  if (!RegExp(r'[A-Za-z]').hasMatch(t) || !RegExp(r'\d').hasMatch(t)) {
    return 'Debe incluir letras y números';
  }
  return null;
}

String? vUuidOptional(String? v) {
  final t = (v ?? '').trim();
  if (t.isEmpty) return null;
  final ok = RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(t);
  return ok ? null : 'Debe ser el UUID de ThingsBoard (36 caracteres)';
}

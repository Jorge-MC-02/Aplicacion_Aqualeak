// Modelos del frontend web (reflejan las respuestas de la API).

DateTime parseUtc(String s) {
  // SQLite devuelve fechas sin zona; se asume UTC.
  final hasZone = s.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(s);
  return DateTime.parse(hasZone ? s : '${s}Z').toLocal();
}

class AppUser {
  final int id;
  final String name;
  final String email;
  final String role;
  final bool isActive;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
  });

  bool get isAdmin => role == 'admin';

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as int,
        name: j['name'] as String,
        email: j['email'] as String,
        role: j['role'] as String,
        isActive: j['is_active'] as bool,
      );
}

class DeviceItem {
  final int id;
  final String name;
  final String? location;
  final String? tbDeviceId;
  final int ownerId;
  final String? ownerName;
  final String? lastState;

  DeviceItem({
    required this.id,
    required this.name,
    this.location,
    this.tbDeviceId,
    required this.ownerId,
    this.ownerName,
    this.lastState,
  });

  factory DeviceItem.fromJson(Map<String, dynamic> j) => DeviceItem(
        id: j['id'] as int,
        name: j['name'] as String,
        location: j['location'] as String?,
        tbDeviceId: j['tb_device_id'] as String?,
        ownerId: j['owner_id'] as int,
        ownerName: j['owner_name'] as String?,
        lastState: j['last_state'] as String?,
      );
}

class EventItem {
  final int id;
  final int deviceId;
  final String? deviceName;
  final String kind;
  final String title;
  final String? description;
  final String severity;
  final String source;
  final DateTime startedAt;
  final DateTime? endedAt;
  final double? durationS;

  EventItem({
    required this.id,
    required this.deviceId,
    this.deviceName,
    required this.kind,
    required this.title,
    this.description,
    required this.severity,
    required this.source,
    required this.startedAt,
    this.endedAt,
    this.durationS,
  });

  factory EventItem.fromJson(Map<String, dynamic> j) => EventItem(
        id: j['id'] as int,
        deviceId: j['device_id'] as int,
        deviceName: j['device_name'] as String?,
        kind: j['kind'] as String,
        title: j['title'] as String,
        description: j['description'] as String?,
        severity: j['severity'] as String,
        source: j['source'] as String,
        startedAt: parseUtc(j['started_at'] as String),
        endedAt:
            j['ended_at'] == null ? null : parseUtc(j['ended_at'] as String),
        durationS: (j['duration_s'] as num?)?.toDouble(),
      );
}

class Telemetry {
  final double? flujoEntrada;
  final double? flujoSalida;
  final double? diferencia;
  final double? presionBar;
  final bool fuga;
  final String estado;
  final bool valvulaPrincipal;
  final bool valvulaEmergencia;

  Telemetry({
    this.flujoEntrada,
    this.flujoSalida,
    this.diferencia,
    this.presionBar,
    required this.fuga,
    required this.estado,
    required this.valvulaPrincipal,
    required this.valvulaEmergencia,
  });

  factory Telemetry.fromJson(Map<String, dynamic> j) => Telemetry(
        flujoEntrada: (j['flujo_entrada'] as num?)?.toDouble(),
        flujoSalida: (j['flujo_salida'] as num?)?.toDouble(),
        diferencia: (j['diferencia'] as num?)?.toDouble(),
        presionBar: (j['presion_bar'] as num?)?.toDouble(),
        fuga: j['fuga'] as bool,
        estado: j['estado'] as String,
        valvulaPrincipal: j['valvula_principal'] as bool,
        valvulaEmergencia: j['valvula_emergencia'] as bool,
      );
}

String fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}:${two(d.second)}';
}

String fmtDuration(double? seconds) {
  if (seconds == null) return '-';
  final s = seconds.round();
  if (s < 60) return '$s s';
  final m = s ~/ 60;
  final r = s % 60;
  if (m < 60) return '$m min $r s';
  return '${m ~/ 60} h ${m % 60} min';
}

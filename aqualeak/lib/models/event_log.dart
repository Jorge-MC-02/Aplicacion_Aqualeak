enum EventCategory { leak, valve, rfid }

class SystemEventLog {
  final String id;
  final String title;
  final String description;
  final String date;
  final String timestamp;
  final String source;
  final String details;
  final EventCategory category;
  final bool isCritical;

  /// Momento exacto del evento (milisegundos desde epoch).
  final int epochMs;

  /// Solo para fugas: duración de la alerta.
  final int? durationSeconds;

  const SystemEventLog({
    required this.id,
    required this.title,
    required this.description,
    required this.date,
    required this.timestamp,
    required this.source,
    required this.details,
    required this.category,
    this.isCritical = false,
    this.epochMs = 0,
    this.durationSeconds,
  });

  SystemEventLog copyWith({
    String? description,
    String? details,
    int? durationSeconds,
  }) {
    return SystemEventLog(
      id: id,
      title: title,
      description: description ?? this.description,
      date: date,
      timestamp: timestamp,
      source: source,
      details: details ?? this.details,
      category: category,
      isCritical: isCritical,
      epochMs: epochMs,
      durationSeconds: durationSeconds ?? this.durationSeconds,
    );
  }
}

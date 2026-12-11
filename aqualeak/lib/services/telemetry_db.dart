import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class TelemetryRecord {
  final int? id;
  final int timestamp; // milisegundos desde epoch
  final double inputFlow;
  final double outputFlow;
  final double flowDifference;
  final double systemPressure;
  final bool isLeak;

  const TelemetryRecord({
    this.id,
    required this.timestamp,
    required this.inputFlow,
    required this.outputFlow,
    required this.flowDifference,
    required this.systemPressure,
    required this.isLeak,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'timestamp': timestamp,
      'input_flow': inputFlow,
      'output_flow': outputFlow,
      'flow_difference': flowDifference,
      'system_pressure': systemPressure,
      'is_leak': isLeak ? 1 : 0,
    };
  }

  factory TelemetryRecord.fromMap(Map<String, dynamic> map) {
    return TelemetryRecord(
      id: map['id'] as int?,
      timestamp: map['timestamp'] as int,
      inputFlow: (map['input_flow'] as num).toDouble(),
      outputFlow: (map['output_flow'] as num).toDouble(),
      flowDifference: (map['flow_difference'] as num).toDouble(),
      systemPressure: (map['system_pressure'] as num).toDouble(),
      isLeak: (map['is_leak'] as int) == 1,
    );
  }
}

class TelemetryDatabase {
  static final TelemetryDatabase instance = TelemetryDatabase._init();
  static Database? _database;

  TelemetryDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('aqualeak_telemetry.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE telemetry_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp INTEGER NOT NULL,
        input_flow REAL NOT NULL,
        output_flow REAL NOT NULL,
        flow_difference REAL NOT NULL,
        system_pressure REAL NOT NULL,
        is_leak INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_timestamp ON telemetry_history(timestamp)');

    // Sembrar datos históricos de los últimos 7 días para pruebas iniciales
    await _seedLastWeekData(db);
  }

  /// Genera puntos representativos de los últimos 7 días si la BD está vacía
  Future<void> _seedLastWeekData(Database db) async {
    final now = DateTime.now();
    final random = Random();
    final batch = db.batch();

    // Un punto cada 2 horas durante los últimos 7 días (84 registros)
    for (int i = 84; i >= 1; i--) {
      final pointTime = now.subtract(Duration(hours: i * 2));
      final isSimulatedLeak = (i == 35 || i == 34); // Un evento de fuga hace ~3 días
      final inFlow = isSimulatedLeak
          ? 16.2 + random.nextDouble() * 0.5
          : 11.8 + random.nextDouble() * 1.4;
      final outFlow = isSimulatedLeak
          ? 9.4 + random.nextDouble() * 0.4
          : inFlow - (random.nextDouble() * 0.08);

      batch.insert('telemetry_history', {
        'timestamp': pointTime.millisecondsSinceEpoch,
        'input_flow': double.parse(inFlow.toStringAsFixed(2)),
        'output_flow': double.parse(outFlow.toStringAsFixed(2)),
        'flow_difference': double.parse((inFlow - outFlow).abs().toStringAsFixed(2)),
        'system_pressure': isSimulatedLeak ? 1.18 : 2.35,
        'is_leak': isSimulatedLeak ? 1 : 0,
      });
    }
    await batch.commit(noResult: true);
  }

  /// Inserta una nueva lectura y limpia registros mayores a 7 días
  Future<void> insertRecord(TelemetryRecord record) async {
    final db = await instance.database;
    await db.insert('telemetry_history', record.toMap());

    // Mantener solo los últimos 7 días
    final sevenDaysAgo = DateTime.now()
        .subtract(const Duration(days: 7))
        .millisecondsSinceEpoch;
    await db.delete(
      'telemetry_history',
      where: 'timestamp < ?',
      whereArgs: [sevenDaysAgo],
    );
  }

  /// Obtiene registros desde una fecha límite hacia adelante
  Future<List<TelemetryRecord>> getRecordsSince(Duration duration) async {
    final db = await instance.database;
    final cutoff = DateTime.now().subtract(duration).millisecondsSinceEpoch;

    final result = await db.query(
      'telemetry_history',
      where: 'timestamp >= ?',
      whereArgs: [cutoff],
      orderBy: 'timestamp ASC',
    );

    return result.map((json) => TelemetryRecord.fromMap(json)).toList();
  }
}
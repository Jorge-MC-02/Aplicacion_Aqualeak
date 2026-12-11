import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/event_log.dart';

/// Guarda la bitácora en el teléfono para que no se pierda al cerrar la app.
class EventLogDatabase {
  static final EventLogDatabase instance = EventLogDatabase._();
  EventLogDatabase._();

  Database? _db;

  Future<Database> get _database async {
    if (_db != null) return _db!;
    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final path = join(await getDatabasesPath(), 'aqualeak_events.db');
    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE event_log (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            description TEXT NOT NULL,
            date TEXT NOT NULL,
            time TEXT NOT NULL,
            source TEXT NOT NULL,
            details TEXT NOT NULL,
            category INTEGER NOT NULL,
            is_critical INTEGER NOT NULL,
            epoch_ms INTEGER NOT NULL,
            duration_s INTEGER
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_event_epoch ON event_log(epoch_ms)',
        );
      },
    );
    return _db!;
  }

  Map<String, Object?> _toMap(SystemEventLog e) => {
        'id': e.id,
        'title': e.title,
        'description': e.description,
        'date': e.date,
        'time': e.timestamp,
        'source': e.source,
        'details': e.details,
        'category': e.category.index,
        'is_critical': e.isCritical ? 1 : 0,
        'epoch_ms': e.epochMs,
        'duration_s': e.durationSeconds,
      };

  /// Inserta o reemplaza (sirve también para actualizar una fuga en curso).
  Future<void> save(SystemEventLog e) async {
    final db = await _database;
    await db.insert('event_log', _toMap(e),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteMany(Set<String> ids) async {
    if (ids.isEmpty) return;
    final db = await _database;
    final marks = List.filled(ids.length, '?').join(',');
    await db.delete('event_log',
        where: 'id IN ($marks)', whereArgs: ids.toList());
  }

  Future<List<SystemEventLog>> loadAll({int limit = 500}) async {
    final db = await _database;
    final rows = await db.query('event_log',
        orderBy: 'epoch_ms DESC', limit: limit);
    return rows.map((r) {
      return SystemEventLog(
        id: r['id'] as String,
        title: r['title'] as String,
        description: r['description'] as String,
        date: r['date'] as String,
        timestamp: r['time'] as String,
        source: r['source'] as String,
        details: r['details'] as String,
        category: EventCategory.values[(r['category'] as int)
            .clamp(0, EventCategory.values.length - 1)],
        isCritical: (r['is_critical'] as int) == 1,
        epochMs: r['epoch_ms'] as int,
        durationSeconds: r['duration_s'] as int?,
      );
    }).toList();
  }
}

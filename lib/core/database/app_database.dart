import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../shared/models/history_entry.dart';
import '../../shared/models/lan_device.dart';
import '../../shared/models/signal_map.dart';
import '../../shared/models/speed_test_result.dart';

class AppDatabase {
  Database? _database;
  Future<Database>? _opening;

  Future<Database> get database => _opening ??= _open();

  Future<Database> _open() async {
    final path = p.join(await getDatabasesPath(), 'wifex.db');
    final db = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE history(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            kind TEXT NOT NULL,
            title TEXT NOT NULL,
            subtitle TEXT NOT NULL,
            payload TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_history_created ON history(created_at DESC)',
        );
        await db.execute('''
          CREATE TABLE speed_tests(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            download_mbps REAL NOT NULL,
            upload_mbps REAL NOT NULL,
            ping_ms REAL NOT NULL,
            jitter_ms REAL NOT NULL,
            loss_percent REAL NOT NULL,
            server TEXT NOT NULL,
            server_location TEXT,
            download_samples TEXT,
            upload_samples TEXT,
            duration_ms INTEGER NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE devices(
            ip TEXT PRIMARY KEY,
            mac TEXT,
            hostname TEXT,
            vendor TEXT,
            rtt_ms REAL,
            open_ports TEXT,
            is_known INTEGER NOT NULL DEFAULT 0,
            is_gateway INTEGER NOT NULL DEFAULT 0,
            custom_name TEXT,
            notes TEXT,
            first_seen INTEGER NOT NULL,
            last_seen INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE maps(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            image_path TEXT NOT NULL,
            width INTEGER NOT NULL,
            height INTEGER NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE signal_points(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            map_id INTEGER NOT NULL,
            x REAL NOT NULL,
            y REAL NOT NULL,
            rssi INTEGER NOT NULL,
            label TEXT,
            created_at INTEGER NOT NULL,
            FOREIGN KEY(map_id) REFERENCES maps(id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_signal_map ON signal_points(map_id)',
        );
        await db.execute('''
          CREATE TABLE settings(
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
    _database = db;
    return db;
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
    _opening = null;
  }

  Future<int> insertHistory(HistoryEntry entry) async {
    final db = await database;
    return db.insert('history', entry.toDbMap());
  }

  Future<List<HistoryEntry>> getHistory({
    HistoryKind? kind,
    String? search,
    int limit = 250,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (kind != null) {
      where.add('kind = ?');
      args.add(kind.key);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add('(title LIKE ? OR subtitle LIKE ? OR payload LIKE ?)');
      final term = '%${search.trim()}%';
      args
        ..add(term)
        ..add(term)
        ..add(term);
    }
    final rows = await db.query(
      'history',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(HistoryEntry.fromDbMap).toList(growable: false);
  }

  Future<void> deleteHistory(int id) async {
    final db = await database;
    await db.delete('history', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearHistory() async {
    final db = await database;
    await db.delete('history');
  }

  Future<int> insertSpeedTest(SpeedTestResult result) async {
    final db = await database;
    return db.insert('speed_tests', result.toDbMap());
  }

  Future<List<SpeedTestResult>> getSpeedTests({int limit = 30}) async {
    final db = await database;
    final rows = await db.query(
      'speed_tests',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(SpeedTestResult.fromDbMap).toList(growable: false);
  }

  Future<void> upsertDevice(LanDevice device) async {
    final db = await database;
    final existing = await db.query(
      'devices',
      where: 'ip = ?',
      whereArgs: [device.ip],
      limit: 1,
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    final firstSeen = existing.isEmpty
        ? now
        : (existing.first['first_seen'] as num?)?.toInt() ?? now;
    await db.insert('devices', {
      'ip': device.ip,
      'mac': device.mac,
      'hostname': device.hostname,
      'vendor': device.vendor,
      'rtt_ms': device.rttMs,
      'open_ports': device.openPorts.join(','),
      'is_known': device.isKnown ? 1 : 0,
      'is_gateway': device.isGateway ? 1 : 0,
      'custom_name': device.customName,
      'notes': device.notes,
      'first_seen': firstSeen,
      'last_seen': device.lastSeen?.millisecondsSinceEpoch ?? now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<LanDevice>> getDevices() async {
    final db = await database;
    final rows = await db.query('devices', orderBy: 'last_seen DESC');
    return rows
        .map((row) {
          final ports = (row['open_ports'] as String?) ?? '';
          return LanDevice(
            ip: (row['ip'] as String?) ?? '',
            mac: row['mac'] as String?,
            hostname: row['hostname'] as String?,
            vendor: row['vendor'] as String?,
            rttMs: (row['rtt_ms'] as num?)?.toDouble(),
            openPorts: ports.isEmpty
                ? const []
                : ports
                      .split(',')
                      .map(int.tryParse)
                      .whereType<int>()
                      .toList(growable: false),
            isKnown: ((row['is_known'] as num?)?.toInt() ?? 0) == 1,
            isGateway: ((row['is_gateway'] as num?)?.toInt() ?? 0) == 1,
            customName: row['custom_name'] as String?,
            notes: row['notes'] as String?,
            lastSeen: DateTime.fromMillisecondsSinceEpoch(
              (row['last_seen'] as num?)?.toInt() ?? 0,
            ),
          );
        })
        .toList(growable: false);
  }

  Future<void> updateDeviceMeta(
    String ip, {
    String? customName,
    String? notes,
    bool? isKnown,
  }) async {
    final db = await database;
    final values = <String, Object?>{};
    if (customName != null) values['custom_name'] = customName;
    if (notes != null) values['notes'] = notes;
    if (isKnown != null) values['is_known'] = isKnown ? 1 : 0;
    if (values.isEmpty) return;
    await db.update('devices', values, where: 'ip = ?', whereArgs: [ip]);
  }

  Future<void> deleteDevice(String ip) async {
    final db = await database;
    await db.delete('devices', where: 'ip = ?', whereArgs: [ip]);
  }

  Future<int> insertMap(FloorMap map) async {
    final db = await database;
    return db.insert('maps', {
      'name': map.name,
      'image_path': map.imagePath,
      'width': map.width,
      'height': map.height,
      'created_at': map.createdAt.millisecondsSinceEpoch,
    });
  }

  Future<List<FloorMap>> getMaps() async {
    final db = await database;
    final rows = await db.query('maps', orderBy: 'created_at DESC');
    return rows.map(FloorMap.fromDbMap).toList(growable: false);
  }

  Future<void> deleteMap(int id) async {
    final db = await database;
    await db.delete('maps', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> insertSignalPoint(SignalPoint point) async {
    final db = await database;
    return db.insert('signal_points', {
      'map_id': point.mapId,
      'x': point.x,
      'y': point.y,
      'rssi': point.rssi,
      'label': point.label,
      'created_at': point.createdAt.millisecondsSinceEpoch,
    });
  }

  Future<List<SignalPoint>> getSignalPoints(int mapId) async {
    final db = await database;
    final rows = await db.query(
      'signal_points',
      where: 'map_id = ?',
      whereArgs: [mapId],
      orderBy: 'created_at ASC',
    );
    return rows.map(SignalPoint.fromDbMap).toList(growable: false);
  }

  Future<void> deleteSignalPoint(int id) async {
    final db = await database;
    await db.delete('signal_points', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }
}

import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/link.dart';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  static Database? _database;

  factory DatabaseService() {
    return _instance;
  }

  DatabaseService._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, 'link_keeper.db');

    return await openDatabase(
      path,
      version: 3,
      onCreate: _createTables,
      onUpgrade: _upgradeTables,
    );
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE saved_links (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        url TEXT UNIQUE NOT NULL,
        title TEXT NOT NULL,
        description TEXT,
        content TEXT,
        image_url TEXT,
        ai_summary TEXT,
        priority TEXT DEFAULT 'medium',
        tags TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    // Create index on url for faster queries
    await db.execute('''
      CREATE INDEX idx_url ON saved_links(url)
    ''');

    // Create index on created_at for sorting
    await db.execute('''
      CREATE INDEX idx_created_at ON saved_links(created_at)
    ''');

    await _createUsageTables(db);
  }

  Future<void> _upgradeTables(
      Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createUsageTables(db);
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE saved_links ADD COLUMN ai_summary TEXT');
    }
  }

  Future<void> _createUsageTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_profile (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        name TEXT NOT NULL,
        email TEXT NOT NULL,
        profession TEXT NOT NULL,
        logged_in INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        last_login_at TEXT,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS app_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        email TEXT NOT NULL,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        duration_seconds INTEGER DEFAULT 0
      )
    ''');
  }

  // Add a new link
  Future<int> addLink(SavedLink link) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();

    try {
      return await db.insert(
        'saved_links',
        {
          ...link.toMap(),
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.abort,
      );
    } catch (e) {
      throw Exception('Link already exists');
    }
  }

  // Get all links
  Future<List<SavedLink>> getAllLinks() async {
    final db = await database;
    final maps = await db.query(
      'saved_links',
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => SavedLink.fromMap(maps[i]));
  }

  // Get links by priority
  Future<List<SavedLink>> getLinksByPriority(Priority priority) async {
    final db = await database;
    final priorityString = priority.toString().split('.').last;
    final maps = await db.query(
      'saved_links',
      where: 'priority = ?',
      whereArgs: [priorityString],
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => SavedLink.fromMap(maps[i]));
  }

  // Search links
  Future<List<SavedLink>> searchLinks(String query) async {
    final db = await database;
    final searchTerm = '%$query%';
    final maps = await db.query(
      'saved_links',
      where: 'title LIKE ? OR description LIKE ? OR ai_summary LIKE ? OR tags LIKE ?',
      whereArgs: [searchTerm, searchTerm, searchTerm, searchTerm],
      orderBy: 'created_at DESC',
    );
    return List.generate(maps.length, (i) => SavedLink.fromMap(maps[i]));
  }

  // Get link by id
  Future<SavedLink?> getLinkById(int id) async {
    final db = await database;
    final maps = await db.query(
      'saved_links',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (maps.isNotEmpty) {
      return SavedLink.fromMap(maps.first);
    }
    return null;
  }

  // Update link
  Future<int> updateLink(SavedLink link) async {
    final db = await database;
    final values = link.toMap()..remove('id');
    return await db.update(
      'saved_links',
      {
        ...values,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [link.id],
    );
  }

  // Delete link
  Future<int> deleteLink(int id) async {
    final db = await database;
    return await db.delete(
      'saved_links',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Get statistics
  Future<Map<String, int>> getStats() async {
    final db = await database;

    final total = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM saved_links')) ??
        0;

    final high = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM saved_links WHERE priority = ?', ['high'])) ??
        0;

    final medium = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM saved_links WHERE priority = ?',
            ['medium'])) ??
        0;

    final low = Sqflite.firstIntValue(await db.rawQuery(
            'SELECT COUNT(*) FROM saved_links WHERE priority = ?', ['low'])) ??
        0;

    return {
      'total': total,
      'high': high,
      'medium': medium,
      'low': low,
    };
  }

  // Check if link exists
  Future<bool> linkExists(String url) async {
    final db = await database;
    final result = await db.query(
      'saved_links',
      where: 'url = ?',
      whereArgs: [url],
    );
    return result.isNotEmpty;
  }

  // Clear all links
  Future<int> clearAllLinks() async {
    final db = await database;
    return await db.delete('saved_links');
  }

  Future<Map<String, dynamic>?> getCurrentProfile() async {
    final db = await database;
    final rows = await db.query(
      'app_profile',
      where: 'id = ? AND logged_in = ?',
      whereArgs: [1, 1],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> loginUser({
    required String name,
    required String email,
    required String profession,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.insert(
      'app_profile',
      {
        'id': 1,
        'name': name,
        'email': email,
        'profession': profession,
        'logged_in': 1,
        'created_at': now,
        'last_login_at': now,
        'updated_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> logoutUser() async {
    final db = await database;
    await endOpenSessions();
    await db.update(
      'app_profile',
      {
        'logged_in': 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<int?> startSession() async {
    final profile = await getCurrentProfile();
    if (profile == null) return null;

    final db = await database;
    final openSession = await db.query(
      'app_sessions',
      where: 'email = ? AND ended_at IS NULL',
      whereArgs: [profile['email']],
      limit: 1,
    );
    if (openSession.isNotEmpty) return openSession.first['id'] as int;

    return db.insert(
      'app_sessions',
      {
        'email': profile['email'],
        'started_at': DateTime.now().toIso8601String(),
      },
    );
  }

  Future<void> endSession(int? id) async {
    if (id == null) return;
    final db = await database;
    final rows = await db.query(
      'app_sessions',
      where: 'id = ? AND ended_at IS NULL',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final startedAt = DateTime.parse(rows.first['started_at'] as String);
    final endedAt = DateTime.now();
    await db.update(
      'app_sessions',
      {
        'ended_at': endedAt.toIso8601String(),
        'duration_seconds': endedAt.difference(startedAt).inSeconds,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> endOpenSessions() async {
    final db = await database;
    final rows = await db.query(
      'app_sessions',
      where: 'ended_at IS NULL',
    );
    for (final row in rows) {
      await endSession(row['id'] as int);
    }
  }

  Future<Map<String, int>> getUsageStats() async {
    final db = await database;
    final profile = await getCurrentProfile();
    final email = profile?['email'];
    if (email == null) {
      return {'sessions': 0, 'totalSeconds': 0};
    }

    final sessions = Sqflite.firstIntValue(await db.rawQuery(
          'SELECT COUNT(*) FROM app_sessions WHERE email = ?',
          [email],
        )) ??
        0;
    final totalSeconds = Sqflite.firstIntValue(await db.rawQuery(
          'SELECT SUM(duration_seconds) FROM app_sessions WHERE email = ?',
          [email],
        )) ??
        0;

    return {'sessions': sessions, 'totalSeconds': totalSeconds};
  }
}

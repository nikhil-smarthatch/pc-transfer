import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../../core/constants.dart';
import '../models/transfer_record.dart';

class DatabaseService {
  static Database? _database;

  static Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final path = join(databasesPath, AppConstants.dbName);

    return await openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE transfers (
        id TEXT PRIMARY KEY,
        fileName TEXT NOT NULL,
        fileSize INTEGER NOT NULL,
        fileType TEXT NOT NULL,
        direction TEXT NOT NULL,
        status TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        savePath TEXT,
        errorMessage TEXT,
        senderDeviceName TEXT,
        receiverDeviceName TEXT,
        transferDurationMs INTEGER
      )
    ''');

    // Index for faster queries
    await db.execute('''
      CREATE INDEX idx_transfers_timestamp ON transfers(timestamp DESC)
    ''');

    await db.execute('''
      CREATE INDEX idx_transfers_status ON transfers(status)
    ''');
  }

  static Future<void> _onUpgrade(
      Database db, int oldVersion, int newVersion) async {
    // Handle future migrations here
  }

  // CRUD Operations
  static Future<String> insertTransfer(TransferRecord record) async {
    final db = await database;
    await db.insert(
      'transfers',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return record.id;
  }

  static Future<List<TransferRecord>> getAllTransfers({int limit = 100}) async {
    final db = await database;
    final maps = await db.query(
      'transfers',
      orderBy: 'timestamp DESC',
      limit: limit,
    );
    return maps.map((map) => TransferRecord.fromMap(map)).toList();
  }

  static Future<List<TransferRecord>> getTransfersByStatus(
      TransferStatus status) async {
    final db = await database;
    final maps = await db.query(
      'transfers',
      where: 'status = ?',
      whereArgs: [status.toString().split('.').last],
      orderBy: 'timestamp DESC',
    );
    return maps.map((map) => TransferRecord.fromMap(map)).toList();
  }

  static Future<List<TransferRecord>> getTransfersByDirection(
      TransferDirection direction) async {
    final db = await database;
    final maps = await db.query(
      'transfers',
      where: 'direction = ?',
      whereArgs: [direction.toString().split('.').last],
      orderBy: 'timestamp DESC',
    );
    return maps.map((map) => TransferRecord.fromMap(map)).toList();
  }

  static Future<TransferRecord?> getTransferById(String id) async {
    final db = await database;
    final maps = await db.query(
      'transfers',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isNotEmpty) {
      return TransferRecord.fromMap(maps.first);
    }
    return null;
  }

  static Future<void> updateTransfer(TransferRecord record) async {
    final db = await database;
    await db.update(
      'transfers',
      record.toMap(),
      where: 'id = ?',
      whereArgs: [record.id],
    );
  }

  static Future<void> updateTransferStatus(
    String id,
    TransferStatus status, {
    String? errorMessage,
    int? transferDurationMs,
  }) async {
    final db = await database;
    final updates = <String, dynamic>{
      'status': status.toString().split('.').last
    };
    if (errorMessage != null) {
      updates['errorMessage'] = errorMessage;
    }
    if (transferDurationMs != null) {
      updates['transferDurationMs'] = transferDurationMs;
    }

    await db.update(
      'transfers',
      updates,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> deleteTransfer(String id) async {
    final db = await database;
    await db.delete(
      'transfers',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> deleteAllTransfers() async {
    final db = await database;
    await db.delete('transfers');
  }

  static Future<void> deleteOldTransfers(int daysToKeep) async {
    final db = await database;
    final cutoff = DateTime.now().subtract(Duration(days: daysToKeep));
    await db.delete(
      'transfers',
      where: 'timestamp < ?',
      whereArgs: [cutoff.millisecondsSinceEpoch],
    );
  }

  static Future<int> getTransferCount() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM transfers');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<int> getSuccessfulTransferCount() async {
    final db = await database;
    final result = await db.rawQuery(
      "SELECT COUNT(*) as count FROM transfers WHERE status = 'completed'",
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  static Future<int> getTotalBytesTransferred() async {
    final db = await database;
    final result = await db.rawQuery(
      "SELECT SUM(fileSize) as total FROM transfers WHERE status = 'completed'",
    );
    return (result.first['total'] as num?)?.toInt() ?? 0;
  }

  static Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }

  // Alias methods for history screen compatibility
  static Future<List<TransferRecord>> getTransferHistory() async {
    return getAllTransfers();
  }

  static Future<void> clearHistory() async {
    return deleteAllTransfers();
  }
}

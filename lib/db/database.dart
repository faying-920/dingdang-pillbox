import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../models/medicine.dart';
import '../models/record.dart';
import '../models/schedule.dart';

/// 本地数据库助手：单例模式，应用内只打开一次数据库。
///
/// 表结构：
/// - medicines：药品档案
/// - schedules：用药计划（药 × 时段）
/// - records：每日服药打卡记录
class DatabaseHelper {
  DatabaseHelper._private();
  static final DatabaseHelper instance = DatabaseHelper._private();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'dingdang.db');

    return openDatabase(
      path,
      version: 4,
      onCreate: (db, version) async {
        await _createMedicines(db);
        await _createSchedules(db);
        await _createRecords(db);
        await _seedSampleData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // 从 v1 升级：补建计划表与打卡记录表
        if (oldVersion < 2) {
          await _createSchedules(db);
          await _createRecords(db);
          // 兜底：旧版本录入、还没有任何计划的药，默认安排到早上
          await db.execute('''
            INSERT INTO schedules (medicine_id, time_slot)
            SELECT id, 'morning' FROM medicines
            WHERE id NOT IN (SELECT medicine_id FROM schedules)
          ''');
        }
        // 从 v2 升级：medicines 表补 AI 用药提示列
        if (oldVersion < 3) {
          await db.execute(
              'ALTER TABLE medicines ADD COLUMN advice TEXT');
        }
        // 从 v3 升级：计划表补具体提醒时间列，并按时段默认时间回填。
        if (oldVersion < 4) {
          await db.execute(
              'ALTER TABLE schedules ADD COLUMN time_text TEXT');
          await db.execute('''
            UPDATE schedules SET time_text = CASE time_slot
              WHEN 'morning' THEN '08:00'
              WHEN 'noon' THEN '12:00'
              WHEN 'evening' THEN '18:00'
              WHEN 'bedtime' THEN '21:00'
              ELSE '08:00'
            END
            WHERE time_text IS NULL OR time_text = ''
          ''');
        }
      },
    );
  }

  Future<void> _createMedicines(Database db) async {
    await db.execute('''
      CREATE TABLE medicines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        generic_name TEXT,
        dosage_form TEXT,
        spec TEXT,
        dose TEXT,
        frequency TEXT,
        stock INTEGER,
        expiry_date TEXT,
        note TEXT,
        advice TEXT,
        created_at TEXT
      )
    ''');
  }

  Future<void> _createSchedules(Database db) async {
    await db.execute('''
      CREATE TABLE schedules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL,
        time_slot TEXT NOT NULL,
        time_text TEXT NOT NULL DEFAULT '08:00'
      )
    ''');
  }

  Future<void> _createRecords(Database db) async {
    await db.execute('''
      CREATE TABLE records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL,
        time_slot TEXT NOT NULL,
        plan_date TEXT NOT NULL,
        taken_at TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        UNIQUE(medicine_id, time_slot, plan_date)
      )
    ''');
  }

  /// 首次安装时写入两条示例药品，方便打开应用即可看到今日安排与统计效果。
  Future<void> _seedSampleData(Database db) async {
    final now = DateTime.now().toIso8601String();
    final samples = [
      {
        'name': '维生素C片',
        'generic_name': '维生素C',
        'dosage_form': '片剂',
        'spec': '0.1g',
        'dose': '1片',
        'frequency': '每日1次',
        'stock': 60,
        'expiry_date': '2027-12-31',
        'note': '饭后服用',
        'advice': '',
        'created_at': now,
        'slots': [
          {'slot': 'morning', 'time': '08:00'},
        ],
      },
      {
        'name': '布洛芬缓释胶囊',
        'generic_name': '布洛芬',
        'dosage_form': '胶囊',
        'spec': '0.3g',
        'dose': '1粒',
        'frequency': '每日2次',
        'stock': 24,
        'expiry_date': '2027-12-31',
        'note': '发热或疼痛时遵医嘱服用',
        'advice': '',
        'created_at': now,
        'slots': [
          {'slot': 'morning', 'time': '08:00'},
          {'slot': 'evening', 'time': '18:00'},
        ],
      },
    ];

    for (final sample in samples) {
      final entries = (sample.remove('slots') as List)
          .cast<Map<String, dynamic>>();
      final medicineId = await db.insert('medicines', sample);
      for (final entry in entries) {
        await db.insert('schedules', {
          'medicine_id': medicineId,
          'time_slot': entry['slot'],
          'time_text': entry['time'],
        });
      }
    }
  }

  // ---------- 药品档案 ----------

  /// 查询全部药品，按录入时间倒序
  Future<List<Medicine>> getAllMedicines() async {
    final db = await database;
    final rows = await db.query('medicines', orderBy: 'created_at DESC');
    return rows.map((row) => Medicine.fromMap(row)).toList();
  }

  /// 新增一条药品，返回新记录 id
  Future<int> insertMedicine(Medicine medicine) async {
    final db = await database;
    return db.insert('medicines', medicine.toMap());
  }

  /// 更新一条药品
  Future<int> updateMedicine(Medicine medicine) async {
    final db = await database;
    return db.update(
      'medicines',
      medicine.toMap(),
      where: 'id = ?',
      whereArgs: [medicine.id],
    );
  }

  /// 删除一条药品，并级联删除其计划与打卡记录
  Future<int> deleteMedicine(int id) async {
    final db = await database;
    await db.delete('schedules', where: 'medicine_id = ?', whereArgs: [id]);
    await db.delete('records', where: 'medicine_id = ?', whereArgs: [id]);
    return db.delete('medicines', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- 用药计划 ----------

  /// 查询全部用药计划
  Future<List<Schedule>> getAllSchedules() async {
    final db = await database;
    final rows = await db.query('schedules');
    return rows.map((row) => Schedule.fromMap(row)).toList();
  }

  /// 查询某种药已选的计划列表（时段 + 具体提醒时间）
  Future<List<Schedule>> getSchedulesForMedicine(int medicineId) async {
    final db = await database;
    final rows = await db.query(
      'schedules',
      where: 'medicine_id = ?',
      whereArgs: [medicineId],
    );
    return rows.map((r) => Schedule.fromMap(r)).toList();
  }

  /// 覆盖更新某种药的计划：先清空旧计划，再写入新选择（含提醒时分）。
  Future<void> replaceSchedules(int medicineId, List<Schedule> entries) async {
    final db = await database;
    await db.delete('schedules',
        where: 'medicine_id = ?', whereArgs: [medicineId]);
    for (final entry in entries) {
      await db.insert('schedules', {
        'medicine_id': medicineId,
        'time_slot': entry.timeSlot,
        'time_text': entry.timeText,
      });
    }
  }

  // ---------- 打卡记录 ----------

  /// 查询全部历史打卡记录（用于依从率统计）。
  Future<List<Record>> getAllRecords() async {
    final db = await database;
    final rows = await db.query('records', orderBy: 'plan_date DESC');
    return rows.map((row) => Record.fromMap(row)).toList();
  }

  /// 查询某一天的全部打卡记录
  Future<List<Record>> getRecordsForDate(String planDate) async {
    final db = await database;
    final rows = await db.query(
      'records',
      where: 'plan_date = ?',
      whereArgs: [planDate],
    );
    return rows.map((row) => Record.fromMap(row)).toList();
  }

  /// 把某药某时段标记为已服用（已存在则更新，不存在则插入）。
  Future<void> markTaken(
      int medicineId, String slot, String planDate) async {
    final db = await database;
    final existing = await db.query(
      'records',
      where: 'medicine_id = ? AND time_slot = ? AND plan_date = ?',
      whereArgs: [medicineId, slot, planDate],
    );
    final now = DateTime.now().toIso8601String();
    if (existing.isEmpty) {
      await db.insert('records', {
        'medicine_id': medicineId,
        'time_slot': slot,
        'plan_date': planDate,
        'taken_at': now,
        'status': 'taken',
      });
    } else {
      await db.update(
        'records',
        {'taken_at': now, 'status': 'taken'},
        where: 'id = ?',
        whereArgs: [existing.first['id']],
      );
    }
  }
}

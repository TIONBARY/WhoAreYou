import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/business_card.dart';

/// 정렬 기준.
enum CardSort { recent, name, company }

/// 명함 저장소. sqflite 하나만 물고 있는 단순 싱글턴이다.
class CardRepository {
  CardRepository._();
  static final CardRepository instance = CardRepository._();

  static const _dbName = 'way_cards.db';
  static const _dbVersion = 1;
  static const _table = 'cards';

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, _dbName),
      version: _dbVersion,
      onCreate: _onCreate,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_table (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL DEFAULT '',
        company TEXT NOT NULL DEFAULT '',
        job_title TEXT NOT NULL DEFAULT '',
        department TEXT NOT NULL DEFAULT '',
        mobile TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        fax TEXT NOT NULL DEFAULT '',
        email TEXT NOT NULL DEFAULT '',
        website TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        memo TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '',
        front_image TEXT,
        back_image TEXT,
        accent_color INTEGER NOT NULL DEFAULT 3046399,
        favorite INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_cards_name ON $_table(name)');
    await db.execute('CREATE INDEX idx_cards_company ON $_table(company)');
  }

  String _orderBy(CardSort sort) {
    switch (sort) {
      case CardSort.name:
        return 'name COLLATE NOCASE ASC, company COLLATE NOCASE ASC';
      case CardSort.company:
        return 'company COLLATE NOCASE ASC, name COLLATE NOCASE ASC';
      case CardSort.recent:
        return 'updated_at DESC';
    }
  }

  Future<List<BusinessCard>> fetch({
    String query = '',
    bool favoritesOnly = false,
    String? tag,
    CardSort sort = CardSort.recent,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];

    final q = query.trim();
    if (q.isNotEmpty) {
      const cols = ['name', 'company', 'job_title', 'department', 'mobile', 'phone', 'email', 'website', 'address', 'memo', 'tags'];
      where.add('(${cols.map((c) => '$c LIKE ?').join(' OR ')})');
      args.addAll(List.filled(cols.length, '%$q%'));
    }
    if (favoritesOnly) where.add('favorite = 1');
    if (tag != null && tag.isNotEmpty) {
      where.add('(tags = ? OR tags LIKE ? OR tags LIKE ? OR tags LIKE ?)');
      args.addAll([tag, '$tag,%', '%,$tag', '%,$tag,%']);
    }

    final rows = await db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: _orderBy(sort),
    );
    return rows.map(BusinessCard.fromMap).toList();
  }

  Future<BusinessCard?> findById(int id) async {
    final db = await database;
    final rows = await db.query(_table, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return BusinessCard.fromMap(rows.first);
  }

  Future<int> insert(BusinessCard card) async {
    final db = await database;
    final now = DateTime.now();
    return db.insert(_table, card.copyWith(createdAt: now, updatedAt: now).toMap());
  }

  Future<int> update(BusinessCard card) async {
    assert(card.id != null, '수정하려면 id가 있어야 한다');
    final db = await database;
    return db.update(
      _table,
      card.copyWith(updatedAt: DateTime.now()).toMap(),
      where: 'id = ?',
      whereArgs: [card.id],
    );
  }

  Future<BusinessCard> save(BusinessCard card) async {
    if (card.id == null) {
      final id = await insert(card);
      return (await findById(id))!;
    }
    await update(card);
    return (await findById(card.id!))!;
  }

  Future<int> delete(int id) async {
    final db = await database;
    return db.delete(_table, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> toggleFavorite(BusinessCard card) async {
    final db = await database;
    await db.update(
      _table,
      {'favorite': card.favorite ? 0 : 1, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [card.id],
    );
  }

  /// 등록된 모든 태그를 사용 빈도 높은 순으로.
  Future<List<String>> allTags() async {
    final db = await database;
    final rows = await db.query(_table, columns: ['tags'], where: "tags <> ''");
    final counts = <String, int>{};
    for (final row in rows) {
      for (final tag in ((row['tags'] as String?) ?? '').split(',')) {
        final t = tag.trim();
        if (t.isEmpty) continue;
        counts[t] = (counts[t] ?? 0) + 1;
      }
    }
    final tags = counts.keys.toList()
      ..sort((a, b) {
        final c = counts[b]!.compareTo(counts[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    return tags;
  }

  Future<int> count() async {
    final db = await database;
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $_table')) ?? 0;
  }
}

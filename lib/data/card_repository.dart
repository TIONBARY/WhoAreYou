import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/business_card.dart';
import '../models/card_folder.dart';

/// 폴더 한 칸을 그리는 데 필요한 것들. 폴더가 null이면 '미분류' 칸이다.
class FolderSummary {
  const FolderSummary({
    required this.folder,
    required this.cardCount,
    required this.cover,
  });

  final CardFolder? folder;
  final int cardCount;

  /// 폴더 칸에 겹쳐 보여줄 미리보기 명함. 최근 것부터 최대 3장.
  final List<BusinessCard> cover;

  bool get isUnfiled => folder == null;
  String get name => folder?.name ?? '미분류';
  int get color => folder?.color ?? 0xFF64748B;
}

/// 명함 저장소. sqflite 하나만 물고 있는 단순 싱글턴이다.
///
/// 명함은 사진으로만 담으므로 검색·정렬 기준이 따로 없다. 항상 최근에 손댄 순이다.
/// 분류는 폴더 하나로만 한다. 명함 하나는 폴더 하나에 들어가고, 없으면 미분류다.
class CardRepository {
  CardRepository._();
  static final CardRepository instance = CardRepository._();

  static const _dbName = 'way_cards.db';
  static const _dbVersion = 5;
  static const _table = 'cards';
  static const _folderTable = 'folders';

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dir = await getDatabasesPath();
    _db = await openDatabase(
      p.join(dir, _dbName),
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_table (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        front_image TEXT,
        back_image TEXT,
        front_crop TEXT NOT NULL DEFAULT '',
        back_crop TEXT NOT NULL DEFAULT '',
        back_design TEXT NOT NULL DEFAULT '',
        accent_color INTEGER NOT NULL DEFAULT 3046399,
        folder_id INTEGER,
        favorite INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_cards_updated ON $_table(updated_at)');
    await db.execute('CREATE INDEX idx_cards_folder ON $_table(folder_id)');
    await _createFolderTable(db);
  }

  Future<void> _createFolderTable(Database db) async {
    await db.execute('''
      CREATE TABLE $_folderTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        color INTEGER NOT NULL DEFAULT 3046399,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // 명함 영역(네 모서리)을 담을 자리. 빈 문자열이면 예전처럼 사진 전체를 쓴다.
      await db.execute("ALTER TABLE $_table ADD COLUMN front_crop TEXT NOT NULL DEFAULT ''");
      await db.execute("ALTER TABLE $_table ADD COLUMN back_crop TEXT NOT NULL DEFAULT ''");
    }
    if (oldVersion < 3) {
      // 텍스트 입력을 걷어냈다. 컬럼을 하나씩 지우는 건 SQLite 버전을 타므로
      // 새 표를 만들어 남길 값만 옮겨 담고 갈아 끼운다.
      // 사진이 없던 카드도 행은 그대로 남긴다. 지우는 건 사용자가 할 일이다.
      await db.execute('''
        CREATE TABLE ${_table}_v3 (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          front_image TEXT,
          back_image TEXT,
          front_crop TEXT NOT NULL DEFAULT '',
          back_crop TEXT NOT NULL DEFAULT '',
          accent_color INTEGER NOT NULL DEFAULT 3046399,
          favorite INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await db.execute('''
        INSERT INTO ${_table}_v3
          (id, front_image, back_image, front_crop, back_crop, accent_color, favorite, created_at, updated_at)
        SELECT
          id, front_image, back_image, front_crop, back_crop, accent_color, favorite, created_at, updated_at
        FROM $_table
      ''');
      await db.execute('DROP TABLE $_table');
      await db.execute('ALTER TABLE ${_table}_v3 RENAME TO $_table');
      await db.execute('CREATE INDEX idx_cards_updated ON $_table(updated_at)');
    }
    if (oldVersion < 4) {
      // 분류 폴더. 기존 명함은 전부 미분류(folder_id NULL)로 남는다.
      await _createFolderTable(db);
      await db.execute('ALTER TABLE $_table ADD COLUMN folder_id INTEGER');
      await db.execute('CREATE INDEX idx_cards_folder ON $_table(folder_id)');
    }
    if (oldVersion < 5) {
      // 앞면만 있는 명함에 그려 줄 뒷면 설계도(JSON 한 줄).
      // 빈 문자열이면 그려 둔 뒷면이 없다는 뜻이라 예전처럼 카드 색 빈 면이 나온다.
      await db.execute("ALTER TABLE $_table ADD COLUMN back_design TEXT NOT NULL DEFAULT ''");
    }
  }

  /// 최근에 손댄 순으로 가져온다.
  ///
  /// [favoritesOnly]면 즐겨찾기만, [folderId]를 주면 그 폴더만,
  /// [unfiledOnly]면 어느 폴더에도 안 들어간 것만.
  Future<List<BusinessCard>> fetch({
    bool favoritesOnly = false,
    int? folderId,
    bool unfiledOnly = false,
    int? limit,
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object?>[];
    if (favoritesOnly) where.add('favorite = 1');
    if (unfiledOnly) {
      where.add('folder_id IS NULL');
    } else if (folderId != null) {
      where.add('folder_id = ?');
      args.add(folderId);
    }

    final rows = await db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'updated_at DESC',
      limit: limit,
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

  // ── 분류 폴더 ───────────────────────────────────────────────────────────────

  Future<List<CardFolder>> folders() async {
    final db = await database;
    final rows = await db.query(
      _folderTable,
      orderBy: 'sort_order ASC, name COLLATE NOCASE ASC',
    );
    return rows.map(CardFolder.fromMap).toList();
  }

  Future<CardFolder?> findFolder(int id) async {
    final db = await database;
    final rows =
        await db.query(_folderTable, where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return CardFolder.fromMap(rows.first);
  }

  Future<CardFolder> saveFolder(CardFolder folder) async {
    final db = await database;
    if (folder.id == null) {
      // 새 폴더는 맨 뒤로 보낸다.
      final maxOrder = Sqflite.firstIntValue(
            await db.rawQuery('SELECT MAX(sort_order) FROM $_folderTable'),
          ) ??
          0;
      final id = await db.insert(
        _folderTable,
        folder.copyWith(sortOrder: maxOrder + 1, createdAt: DateTime.now()).toMap(),
      );
      return (await findFolder(id))!;
    }
    await db.update(_folderTable, folder.toMap(),
        where: 'id = ?', whereArgs: [folder.id]);
    return (await findFolder(folder.id!))!;
  }

  /// 폴더만 지운다. 안에 있던 명함은 미분류로 빠질 뿐 사라지지 않는다.
  Future<void> deleteFolder(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.update(
        _table,
        {'folder_id': null},
        where: 'folder_id = ?',
        whereArgs: [id],
      );
      await txn.delete(_folderTable, where: 'id = ?', whereArgs: [id]);
    });
  }

  /// 명함을 폴더로 옮긴다. [folderId]가 null이면 미분류로 뺀다.
  Future<void> moveToFolder(int cardId, int? folderId) async {
    final db = await database;
    await db.update(
      _table,
      {'folder_id': folderId, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [cardId],
    );
  }

  /// 카테고리 화면에 뿌릴 폴더 목록. 미분류에 뭐가 있으면 맨 앞에 끼워 준다.
  Future<List<FolderSummary>> folderSummaries() async {
    final db = await database;
    final counts = <int?, int>{};
    for (final row in await db.rawQuery(
      'SELECT folder_id, COUNT(*) AS n FROM $_table GROUP BY folder_id',
    )) {
      counts[row['folder_id'] as int?] = (row['n'] as int?) ?? 0;
    }

    final summaries = <FolderSummary>[];
    final unfiled = counts[null] ?? 0;
    if (unfiled > 0) {
      summaries.add(FolderSummary(
        folder: null,
        cardCount: unfiled,
        cover: await fetch(unfiledOnly: true, limit: 3),
      ));
    }
    for (final folder in await folders()) {
      summaries.add(FolderSummary(
        folder: folder,
        cardCount: counts[folder.id] ?? 0,
        cover: await fetch(folderId: folder.id, limit: 3),
      ));
    }
    return summaries;
  }

  Future<int> count() async {
    final db = await database;
    return Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM $_table')) ?? 0;
  }
}

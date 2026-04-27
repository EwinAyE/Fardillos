import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = path.join(dbPath, 'bales_manager.db');

    return openDatabase(
      fullPath,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // Tabla principal de fardos, optimizada para búsquedas rápidas por barcode y filtros operativos.
    await db.execute('''
      CREATE TABLE bales(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        barcode TEXT NOT NULL UNIQUE,
        type TEXT NOT NULL,
        brand TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        entry_date TEXT NOT NULL,
        purchase_price REAL NOT NULL,
        expected_sale_price REAL NOT NULL,
        status TEXT NOT NULL DEFAULT 'available',
        location TEXT,
        sold_price REAL,
        sold_at TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_bales_barcode ON bales(barcode)');
    await db.execute('CREATE INDEX idx_bales_status ON bales(status)');
    await db.execute('CREATE INDEX idx_bales_type ON bales(type)');
    await db.execute('CREATE INDEX idx_bales_brand ON bales(brand)');
  }
}

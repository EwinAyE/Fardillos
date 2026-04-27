import 'package:sqflite/sqflite.dart';

import '../models/bale.dart';
import 'database_service.dart';

class HomeStats {
  const HomeStats({
    required this.availableCount,
    required this.soldCount,
    required this.totalInvestment,
    required this.realizedProfit,
  });

  final int availableCount;
  final int soldCount;
  final double totalInvestment;
  final double realizedProfit;

  factory HomeStats.empty() {
    return const HomeStats(
      availableCount: 0,
      soldCount: 0,
      totalInvestment: 0,
      realizedProfit: 0,
    );
  }
}

class BaleRepository {
  BaleRepository._();

  static final BaleRepository instance = BaleRepository._();

  Future<Database> get _db async => DatabaseService.instance.database;

  Future<bool> barcodeExists(String barcode) async {
    final normalized = barcode.trim();
    if (normalized.isEmpty) {
      return false;
    }
    final db = await _db;
    final result = await db.query(
      'bales',
      columns: const ['id'],
      where: 'barcode = ?',
      whereArgs: [normalized],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  Future<int> createBale(Bale bale) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final payload = bale.toMap()
      ..remove('id')
      ..['created_at'] = now
      ..['updated_at'] = now;

    return db.insert(
      'bales',
      payload,
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> updateBale(Bale bale) async {
    if (bale.id == null) {
      throw ArgumentError('El fardo debe tener ID para actualizarse.');
    }
    final db = await _db;
    final payload = bale.toMap()
      ..remove('id')
      ..['updated_at'] = DateTime.now().toIso8601String();

    return db.update(
      'bales',
      payload,
      where: 'id = ?',
      whereArgs: [bale.id],
    );
  }

  Future<int> markAsSold({
    required int id,
    required double soldPrice,
    DateTime? soldAt,
  }) async {
    final db = await _db;
    final saleDate = soldAt ?? DateTime.now();

    return db.update(
      'bales',
      <String, Object?>{
        'status': BaleStatus.sold.dbValue,
        'sold_price': soldPrice,
        'sold_at': saleDate.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteBale(int id) async {
    final db = await _db;
    return db.delete(
      'bales',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<List<Map<String, Object?>>> exportRowsForTransfer() async {
    final db = await _db;
    final rows = await db.query(
      'bales',
      orderBy: 'id ASC',
    );

    return rows
        .map((row) => Map<String, Object?>.from(row)..remove('id'))
        .toList(growable: false);
  }

  Future<int> importRowsFromTransfer(
    List<Map<String, dynamic>> rows, {
    bool replaceExisting = false,
  }) async {
    final db = await _db;

    return db.transaction((txn) async {
      if (replaceExisting) {
        await txn.delete('bales');
      }

      final nowIso = DateTime.now().toIso8601String();
      final batch = txn.batch();
      var imported = 0;

      for (final row in rows) {
        final barcode = _toTrimmedString(row['barcode']);
        final type = _toTrimmedString(row['type']);
        final brand = _toTrimmedString(row['brand']);

        if (barcode.isEmpty || type.isEmpty || brand.isEmpty) {
          continue;
        }

        final entryDate = DateTime.tryParse(_toTrimmedString(row['entry_date']));
        final soldAt = DateTime.tryParse(_toTrimmedString(row['sold_at']));
        final status = BaleStatusX.fromDb(_toTrimmedString(row['status']));

        batch.insert(
          'bales',
          <String, Object?>{
            'barcode': barcode,
            'type': type,
            'brand': brand,
            'weight_kg': _toDouble(row['weight_kg']),
            'entry_date': (entryDate ?? DateTime.now()).toIso8601String(),
            'purchase_price': _toDouble(row['purchase_price']),
            'expected_sale_price': _toDouble(row['expected_sale_price']),
            'status': status.dbValue,
            'location': _toNullableTrimmedString(row['location']),
            'sold_price': row['sold_price'] == null ? null : _toDouble(row['sold_price']),
            'sold_at': soldAt?.toIso8601String(),
            'created_at': _toTrimmedString(row['created_at']).isEmpty
                ? nowIso
                : _toTrimmedString(row['created_at']),
            'updated_at': nowIso,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        imported++;
      }

      if (imported == 0) {
        return 0;
      }

      await batch.commit(noResult: true);
      return imported;
    });
  }

  Future<Bale?> getByBarcode(String barcode) async {
    final normalized = barcode.trim();
    if (normalized.isEmpty) {
      return null;
    }
    final db = await _db;
    final rows = await db.query(
      'bales',
      where: 'barcode = ?',
      whereArgs: [normalized],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return Bale.fromMap(rows.first);
  }

  Future<List<Bale>> listBales({
    String search = '',
    BaleStatus? status,
    String? type,
    String? brand,
  }) async {
    final db = await _db;
    final where = <String>[];
    final whereArgs = <Object?>[];

    final normalizedSearch = search.trim();
    if (normalizedSearch.isNotEmpty) {
      // Búsqueda flexible para resolver en una sola caja de texto.
      where.add('(barcode LIKE ? OR type LIKE ? OR brand LIKE ?)');
      whereArgs.addAll([
        '%$normalizedSearch%',
        '%$normalizedSearch%',
        '%$normalizedSearch%',
      ]);
    }

    if (status != null) {
      where.add('status = ?');
      whereArgs.add(status.dbValue);
    }

    if (type != null && type.trim().isNotEmpty) {
      where.add('type = ?');
      whereArgs.add(type.trim());
    }

    if (brand != null && brand.trim().isNotEmpty) {
      where.add('brand = ?');
      whereArgs.add(brand.trim());
    }

    final rows = await db.query(
      'bales',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: whereArgs,
      orderBy: 'entry_date DESC, id DESC',
    );

    return rows.map(Bale.fromMap).toList();
  }

  Future<List<Bale>> getRecentBales({int limit = 6}) async {
    final db = await _db;
    final rows = await db.query(
      'bales',
      orderBy: 'updated_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(Bale.fromMap).toList();
  }

  Future<List<String>> getDistinctValues(String column) async {
    _validateColumn(column);
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT DISTINCT $column
      FROM bales
      WHERE $column IS NOT NULL AND TRIM($column) <> ''
      ORDER BY $column ASC
      ''',
    );
    return rows
        .map((row) => row[column] as String?)
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Future<List<String>> getFrequentValues(String column, {int limit = 6}) async {
    _validateColumn(column);
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT $column, COUNT(*) as total
      FROM bales
      WHERE $column IS NOT NULL AND TRIM($column) <> ''
      GROUP BY $column
      ORDER BY total DESC, $column ASC
      LIMIT ?
      ''',
      [limit],
    );
    return rows
        .map((row) => row[column] as String?)
        .whereType<String>()
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  Future<HomeStats> getHomeStats() async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT
        SUM(CASE WHEN status = 'available' THEN 1 ELSE 0 END) AS available_count,
        SUM(CASE WHEN status = 'sold' THEN 1 ELSE 0 END) AS sold_count,
        COALESCE(SUM(purchase_price), 0) AS investment_total,
        COALESCE(SUM(CASE WHEN status = 'sold' THEN COALESCE(sold_price, expected_sale_price) - purchase_price ELSE 0 END), 0) AS realized_profit
      FROM bales
      ''',
    );

    if (rows.isEmpty) {
      return HomeStats.empty();
    }

    final row = rows.first;
    return HomeStats(
      availableCount: _toInt(row['available_count']),
      soldCount: _toInt(row['sold_count']),
      totalInvestment: _toDouble(row['investment_total']),
      realizedProfit: _toDouble(row['realized_profit']),
    );
  }

  void _validateColumn(String column) {
    const allowedColumns = <String>{'type', 'brand'};
    if (!allowedColumns.contains(column)) {
      throw ArgumentError('Columna no permitida: $column');
    }
  }

  int _toInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return 0;
  }

  double _toDouble(Object? value) {
    if (value is int) {
      return value.toDouble();
    }
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    return 0;
  }

  String _toTrimmedString(Object? value) {
    if (value == null) {
      return '';
    }
    return value.toString().trim();
  }

  String? _toNullableTrimmedString(Object? value) {
    final text = _toTrimmedString(value);
    return text.isEmpty ? null : text;
  }
}

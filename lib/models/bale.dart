enum BaleStatus {
  available,
  sold,
}

extension BaleStatusX on BaleStatus {
  String get dbValue {
    switch (this) {
      case BaleStatus.available:
        return 'available';
      case BaleStatus.sold:
        return 'sold';
    }
  }

  String get label {
    switch (this) {
      case BaleStatus.available:
        return 'Disponible';
      case BaleStatus.sold:
        return 'Vendido';
    }
  }

  static BaleStatus fromDb(String? value) {
    return value == BaleStatus.sold.dbValue ? BaleStatus.sold : BaleStatus.available;
  }
}

class Bale {
  const Bale({
    this.id,
    required this.barcode,
    required this.type,
    required this.brand,
    required this.weightKg,
    required this.entryDate,
    required this.purchasePrice,
    required this.expectedSalePrice,
    required this.status,
    this.location,
    this.soldPrice,
    this.soldAt,
  });

  final int? id;
  final String barcode;
  final String type;
  final String brand;
  final double weightKg;
  final DateTime entryDate;
  final double purchasePrice;
  final double expectedSalePrice;
  final BaleStatus status;
  final String? location;
  final double? soldPrice;
  final DateTime? soldAt;

  bool get isSold => status == BaleStatus.sold;

  double get estimatedProfit => expectedSalePrice - purchasePrice;

  double get realizedProfit {
    if (!isSold) {
      return 0;
    }
    return (soldPrice ?? 0) - purchasePrice;
  }

  Bale copyWith({
    int? id,
    String? barcode,
    String? type,
    String? brand,
    double? weightKg,
    DateTime? entryDate,
    double? purchasePrice,
    double? expectedSalePrice,
    BaleStatus? status,
    String? location,
    double? soldPrice,
    DateTime? soldAt,
    bool clearLocation = false,
    bool clearSoldData = false,
  }) {
    return Bale(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      type: type ?? this.type,
      brand: brand ?? this.brand,
      weightKg: weightKg ?? this.weightKg,
      entryDate: entryDate ?? this.entryDate,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      expectedSalePrice: expectedSalePrice ?? this.expectedSalePrice,
      status: status ?? this.status,
      location: clearLocation ? null : (location ?? this.location),
      soldPrice: clearSoldData ? null : (soldPrice ?? this.soldPrice),
      soldAt: clearSoldData ? null : (soldAt ?? this.soldAt),
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'barcode': barcode,
      'type': type,
      'brand': brand,
      'weight_kg': weightKg,
      'entry_date': entryDate.toIso8601String(),
      'purchase_price': purchasePrice,
      'expected_sale_price': expectedSalePrice,
      'status': status.dbValue,
      'location': location,
      'sold_price': soldPrice,
      'sold_at': soldAt?.toIso8601String(),
    };
  }

  factory Bale.fromMap(Map<String, Object?> map) {
    return Bale(
      id: map['id'] as int?,
      barcode: (map['barcode'] as String?) ?? '',
      type: (map['type'] as String?) ?? '',
      brand: (map['brand'] as String?) ?? '',
      weightKg: _toDouble(map['weight_kg']),
      entryDate: DateTime.tryParse((map['entry_date'] as String?) ?? '') ?? DateTime.now(),
      purchasePrice: _toDouble(map['purchase_price']),
      expectedSalePrice: _toDouble(map['expected_sale_price']),
      status: BaleStatusX.fromDb(map['status'] as String?),
      location: map['location'] as String?,
      soldPrice: map['sold_price'] == null ? null : _toDouble(map['sold_price']),
      soldAt: map['sold_at'] == null ? null : DateTime.tryParse(map['sold_at'] as String),
    );
  }

  static double _toDouble(Object? value) {
    if (value is int) {
      return value.toDouble();
    }
    if (value is double) {
      return value;
    }
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value) ?? 0;
    }
    return 0;
  }
}

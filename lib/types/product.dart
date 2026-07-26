class Product {
  final int id;
  final int profileId;
  final String barcode;
  final String name;
  final String? description;
  final num salePrice;
  final num costPrice;
  final int quantity;
  final int minQuantity;
  final int isRegistered;
  final String createdAt;
  final String updatedAt;

  Product({
    required this.id,
    required this.profileId,
    required this.barcode,
    required this.name,
    this.description,
    required this.salePrice,
    required this.costPrice,
    required this.quantity,
    required this.minQuantity,
    required this.isRegistered,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Product.fromMap(Map<String, dynamic> map) {
    return Product(
      id: map['id'] as int,
      profileId: map['profile_id'] as int,
      barcode: map['barcode'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
      salePrice: map['sale_price'] as num,
      costPrice: map['cost_price'] as num,
      quantity: map['quantity'] as int,
      minQuantity: map['min_quantity'] as int,
      isRegistered: map['is_registered'] as int,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'profile_id': profileId,
      'barcode': barcode,
      'name': name,
      'description': description,
      'sale_price': salePrice,
      'cost_price': costPrice,
      'quantity': quantity,
      'min_quantity': minQuantity,
      'is_registered': isRegistered,
      'created_at': createdAt,
      'updated_at': updatedAt,
    };
  }
}

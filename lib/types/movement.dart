import 'enums.dart';

class Movement {
  final int? id;
  final int productId;
  final int? invoiceId;
  final MovementType type;
  final int quantity;
  final int quantityBefore;
  final int quantityAfter;
  final String? notes;
  final String createdAt;
  // Note: might have product_name from JOIN, keep it as dynamic extra
  final String? productName;

  Movement({
    this.id,
    required this.productId,
    this.invoiceId,
    required this.type,
    required this.quantity,
    required this.quantityBefore,
    required this.quantityAfter,
    this.notes,
    required this.createdAt,
    this.productName,
  });

  factory Movement.fromMap(Map<String, dynamic> map) {
    return Movement(
      id: map['id'] as int?,
      productId: map['product_id'] as int,
      invoiceId: map['invoice_id'] as int?,
      type: map['type'] as MovementType,
      quantity: map['quantity'] as int,
      quantityBefore: map['quantity_before'] as int,
      quantityAfter: map['quantity_after'] as int,
      notes: map['notes'] as String?,
      createdAt: map['created_at'] as String,
      productName: map['product_name'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'product_id': productId,
      'invoice_id': invoiceId,
      'type': type,
      'quantity': quantity,
      'quantity_before': quantityBefore,
      'quantity_after': quantityAfter,
      'notes': notes,
      'created_at': createdAt,
      'product_name': productName,
    };
  }
}

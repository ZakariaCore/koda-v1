class InvoiceItem {
  final int? id;
  final int invoiceId;
  final int productId;
  final int quantity;
  final num unitPrice;
  final num total;
  final String createdAt;

  InvoiceItem({
    this.id,
    required this.invoiceId,
    required this.productId,
    required this.quantity,
    required this.unitPrice,
    required this.total,
    required this.createdAt,
  });

  factory InvoiceItem.fromMap(Map<String, dynamic> map) {
    return InvoiceItem(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int,
      productId: map['product_id'] as int,
      quantity: map['quantity'] as int,
      unitPrice: map['unit_price'] as num,
      total: map['total'] as num,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoice_id': invoiceId,
      'product_id': productId,
      'quantity': quantity,
      'unit_price': unitPrice,
      'total': total,
      'created_at': createdAt,
    };
  }
}

class InvoiceItemWithProduct extends InvoiceItem {
  final String productName;
  final String barcode;

  InvoiceItemWithProduct({
    super.id,
    required super.invoiceId,
    required super.productId,
    required super.quantity,
    required super.unitPrice,
    required super.total,
    required super.createdAt,
    required this.productName,
    required this.barcode,
  });

  factory InvoiceItemWithProduct.fromMap(Map<String, dynamic> map) {
    return InvoiceItemWithProduct(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int,
      productId: map['product_id'] as int,
      quantity: map['quantity'] as int,
      unitPrice: map['unit_price'] as num,
      total: map['total'] as num,
      createdAt: map['created_at'] as String,
      productName: map['product_name'] as String,
      barcode: map['barcode'] as String,
    );
  }

  @override
  Map<String, dynamic> toMap() {
    return {
      ...super.toMap(),
      'product_name': productName,
      'barcode': barcode,
    };
  }
}

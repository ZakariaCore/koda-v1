import 'enums.dart';
import 'invoice_item.dart';

class Invoice {
  final int? id;
  final InvoiceType type;
  final int? contactId;
  final String? contactName;
  final num total;
  final String? notes;
  final InvoiceStatus status;
  final String createdAt;

  Invoice({
    this.id,
    required this.type,
    this.contactId,
    this.contactName,
    required this.total,
    this.notes,
    required this.status,
    required this.createdAt,
  });

  factory Invoice.fromMap(Map<String, dynamic> map) {
    return Invoice(
      id: map['id'] as int?,
      type: map['type'] as InvoiceType,
      contactId: map['contact_id'] as int?,
      contactName: map['contact_name'] as String?,
      total: map['total'] as num,
      notes: map['notes'] as String?,
      status: map['status'] as InvoiceStatus,
      createdAt: map['created_at'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'type': type,
      'contact_id': contactId,
      'contact_name': contactName,
      'total': total,
      'notes': notes,
      'status': status,
      'created_at': createdAt,
    };
  }
}

class InvoiceWithContact extends Invoice {
  InvoiceWithContact({
    super.id,
    required super.type,
    super.contactId,
    super.contactName,
    required super.total,
    super.notes,
    required super.status,
    required super.createdAt,
  });

  factory InvoiceWithContact.fromMap(Map<String, dynamic> map) {
    return InvoiceWithContact(
      id: map['id'] as int?,
      type: map['type'] as InvoiceType,
      contactId: map['contact_id'] as int?,
      contactName: map['contact_name'] as String?,
      total: map['total'] as num,
      notes: map['notes'] as String?,
      status: map['status'] as InvoiceStatus,
      createdAt: map['created_at'] as String,
    );
  }

  @override
  Map<String, dynamic> toMap() {
    return {
      ...super.toMap(),
      'contact_name': contactName,
    };
  }
}

class InvoiceWithItems extends InvoiceWithContact {
  final List<InvoiceItemWithProduct> items;

  InvoiceWithItems({
    super.id,
    required super.type,
    super.contactId,
    super.contactName,
    required super.total,
    super.notes,
    required super.status,
    required super.createdAt,
    required this.items,
  });

  factory InvoiceWithItems.fromMapAndItems(Map<String, dynamic> invoiceMap, List<Map<String, dynamic>> itemsList) {
    return InvoiceWithItems(
      id: invoiceMap['id'] as int?,
      type: invoiceMap['type'] as InvoiceType,
      contactId: invoiceMap['contact_id'] as int?,
      contactName: invoiceMap['contact_name'] as String?,
      total: invoiceMap['total'] as num,
      notes: invoiceMap['notes'] as String?,
      status: invoiceMap['status'] as InvoiceStatus,
      createdAt: invoiceMap['created_at'] as String,
      items: itemsList.map((item) => InvoiceItemWithProduct.fromMap(item)).toList(),
    );
  }

  @override
  Map<String, dynamic> toMap() {
    return {
      ...super.toMap(),
      'items': items.map((item) => item.toMap()).toList(),
    };
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:intl/intl.dart' hide TextDirection;
import '../db/database.dart';
import '../db/queries/invoices.dart';
import '../widgets/top_bar.dart';

class InvoiceDetailScreen extends StatefulWidget {
  const InvoiceDetailScreen({super.key, required this.id});
  final String id;

  @override
  State<InvoiceDetailScreen> createState() => _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends State<InvoiceDetailScreen> {
  Map<String, dynamic>? invoice;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _loadInvoice();
  }

  Future<void> _loadInvoice() async {
    final invoiceId = int.tryParse(widget.id);
    if (invoiceId != null) {
      final db = await initDatabase();
      final loadedInvoice = await getInvoiceById(db, invoiceId);
      setState(() {
        invoice = loadedInvoice;
        loading = false;
      });
    } else {
      setState(() {
        loading = false;
      });
    }
  }

  String _getInvoiceTypeLabel(String type) {
    switch (type) {
      case 'cash_sale':
        return 'بيع نقدي';
      case 'credit_sale':
        return 'بيع آجل';
      case 'cash_purchase':
        return 'شراء نقدي';
      case 'credit_purchase':
        return 'شراء آجل';
      case 'warehouse_in':
        return 'دخول بضاعة';
      case 'warehouse_out':
        return 'خروج بضاعة';
      default:
        return type;
    }
  }

  String _formatDate(String dateString) {
    final date = DateTime.parse(dateString);
    return DateFormat.yMMMMd('ar').add_Hm().format(date);
  }

  Future<void> _handleExportPDF() async {
    if (invoice == null) return;
    final isWarehouse = invoice!['type'] == 'warehouse_in' || invoice!['type'] == 'warehouse_out';
    final invoiceId = invoice!['id'];
    final createdAt = invoice!['created_at'];
    final status = invoice!['status'];
    final contactName = invoice!['contact_name'];
    final type = invoice!['type'];
    final items = invoice!['items'] as List<dynamic>;
    final notes = invoice!['notes'];
    final total = invoice!['total'] as num;

    final darkBlue = PdfColor.fromInt(0xFF002B5B);
    final gray = PdfColor.fromInt(0xFF5B6B79);
    final lightBg = PdfColor.fromInt(0xFFF8FAFC);
    final green = PdfColor.fromInt(0xFF00A86B);
    final borderColor = PdfColor.fromInt(0xFFE2E8F0);

    final regularFontData = await rootBundle.load('assets/fonts/Cairo-Regular.ttf');
    final boldFontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf');
    final arabicFont = pw.Font.ttf(regularFontData);
    final arabicFontBold = pw.Font.ttf(boldFontData);

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: arabicFont,
        bold: arabicFontBold,
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                // Header section
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    // Brand and invoice title (right side - RTL)
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'STOCKFLOW',
                          style: pw.TextStyle(
                            fontSize: 28,
                            fontWeight: pw.FontWeight.bold,
                            color: darkBlue,
                          ),
                        ),
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'فاتورة ضريبية مبسطة',
                          style: pw.TextStyle(
                            fontSize: 13,
                            color: gray,
                          ),
                        ),
                      ],
                    ),
                    // Invoice number, QR, date (left side - RTL)
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Container(
                          padding: const pw.EdgeInsets.all(12),
                          decoration: pw.BoxDecoration(
                            color: lightBg,
                            border: pw.Border.all(color: borderColor),
                            borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                          ),
                          child: pw.Row(
                            children: [
                              pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.end,
                                children: [
                                  pw.Text(
                                    'Invoice No.',
                                    style: pw.TextStyle(fontSize: 11, color: gray),
                                  ),
                                  pw.SizedBox(height: 2),
                                  pw.Text(
                                    'INV-${invoiceId.toString().padLeft(4, '0')}',
                                    style: pw.TextStyle(
                                      fontSize: 14,
                                      fontWeight: pw.FontWeight.bold,
                                      color: darkBlue,
                                    ),
                                  ),
                                ],
                              ),
                              pw.SizedBox(width: 12),
                              pw.BarcodeWidget(
                                barcode: pw.Barcode.qrCode(),
                                data: 'INV-$invoiceId',
                                width: 56,
                                height: 56,
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(height: 6),
                        pw.Text(
                          'تاريخ الإصدار: ${_formatDate(createdAt)}',
                          style: pw.TextStyle(fontSize: 12, color: gray),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 24),
                pw.Divider(color: borderColor, height: 1),
                pw.SizedBox(height: 24),

                // 3 info cards
                pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(16),
                        decoration: pw.BoxDecoration(
                          color: lightBg,
                          borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'حالة الفاتورة',
                              style: pw.TextStyle(fontSize: 12, color: gray),
                            ),
                            pw.SizedBox(height: 8),
                            pw.Row(
                              children: [
                                pw.Container(
                                  width: 8,
                                  height: 8,
                                  decoration: pw.BoxDecoration(
                                    color: green,
                                    shape: pw.BoxShape.circle,
                                  ),
                                ),
                                pw.SizedBox(width: 6),
                                pw.Text(
                                  status == 'completed' ? 'مدفوعة ومكتملة' : 'مسودة',
                                  style: pw.TextStyle(
                                    fontSize: 14,
                                    fontWeight: pw.FontWeight.bold,
                                    color: green,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(16),
                        decoration: pw.BoxDecoration(
                          color: lightBg,
                          borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'العميل / الجهة',
                              style: pw.TextStyle(fontSize: 12, color: gray),
                            ),
                            pw.SizedBox(height: 8),
                            pw.Text(
                              contactName ?? 'بدون جهة',
                              style: pw.TextStyle(
                                fontSize: 14,
                                fontWeight: pw.FontWeight.bold,
                                color: darkBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    pw.SizedBox(width: 12),
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(16),
                        decoration: pw.BoxDecoration(
                          color: lightBg,
                          borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'نوع الفاتورة',
                              style: pw.TextStyle(fontSize: 12, color: gray),
                            ),
                            pw.SizedBox(height: 8),
                            pw.Text(
                              _getInvoiceTypeLabel(type),
                              style: pw.TextStyle(
                                fontSize: 14,
                                fontWeight: pw.FontWeight.bold,
                                color: darkBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 24),

                // Items Table
                pw.TableHelper.fromTextArray(
                  context: context,
                  headerDecoration: pw.BoxDecoration(
                    color: darkBlue,
                    borderRadius: pw.BorderRadius.vertical(top: pw.Radius.circular(8)),
                  ),
                  headerStyle: pw.TextStyle(
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 12,
                  ),
                  headerAlignment: pw.Alignment.centerRight,
                  cellAlignment: pw.Alignment.centerRight,
                  cellStyle: const pw.TextStyle(fontSize: 12),
                  border: pw.TableBorder.all(
                    color: borderColor,
                    width: 1,
                  ),
                  headers: [
                    'وصف البند / المنتج',
                    'الكمية',
                    if (!isWarehouse) ...[
                      'سعر الوحدة',
                      'الإجمالي',
                    ],
                  ],
                  data: items.map((item) {
                    final productName = item['product_name'] as String? ?? '';
                    final quantity = item['quantity'].toString();
                    final unitPrice = (item['unit_price'] as num?) ?? 0;
                    final totalItem = (item['total'] as num?) ?? 0;
                    return [
                      productName,
                      quantity,
                      if (!isWarehouse) ...[
                        '\$ ${unitPrice.toStringAsFixed(2)}',
                        '\$ ${totalItem.toStringAsFixed(2)}',
                      ],
                    ];
                  }).toList(),
                ),
                pw.SizedBox(height: 24),

                // Notes section
                if (notes != null)
                  pw.Container(
                    padding: const pw.EdgeInsets.all(16),
                    decoration: pw.BoxDecoration(
                      color: lightBg,
                      borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'ملاحظات',
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: darkBlue,
                          ),
                        ),
                        pw.SizedBox(height: 8),
                        pw.Text(
                          notes.toString(),
                          style: pw.TextStyle(fontSize: 12, color: gray),
                        ),
                      ],
                    ),
                  ),
                if (notes != null) pw.SizedBox(height: 24),

                // Totals box (only for non-warehouse)
                if (!isWarehouse)
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.start,
                    children: [
                      pw.Container(
                        width: 220,
                        padding: const pw.EdgeInsets.all(16),
                        decoration: pw.BoxDecoration(
                          color: lightBg,
                          borderRadius: pw.BorderRadius.all(pw.Radius.circular(12)),
                          border: pw.Border.all(color: borderColor),
                        ),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          children: [
                            pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(
                                  'المجموع الفرعي',
                                  style: pw.TextStyle(fontSize: 13, color: gray),
                                ),
                                pw.Text(
                                  '\$ ${total.toStringAsFixed(2)}',
                                  style: pw.TextStyle(
                                    fontSize: 13,
                                    fontWeight: pw.FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            pw.SizedBox(height: 8),
                            pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(
                                  'الضريبة (%0)',
                                  style: pw.TextStyle(fontSize: 13, color: gray),
                                ),
                                pw.Text(
                                  '\$ 0.00',
                                  style: pw.TextStyle(
                                    fontSize: 13,
                                    color: gray,
                                  ),
                                ),
                              ],
                            ),
                            pw.SizedBox(height: 8),
                            pw.Divider(color: borderColor, height: 1),
                            pw.SizedBox(height: 8),
                            pw.Row(
                              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                              children: [
                                pw.Text(
                                  'الإجمالي المستحق',
                                  style: pw.TextStyle(
                                    fontSize: 14,
                                    fontWeight: pw.FontWeight.bold,
                                    color: darkBlue,
                                  ),
                                ),
                                pw.Text(
                                  '\$ ${total.toStringAsFixed(2)}',
                                  style: pw.TextStyle(
                                    fontSize: 16,
                                    fontWeight: pw.FontWeight.bold,
                                    color: darkBlue,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                pw.Spacer(),

                // Footer
                pw.Divider(color: borderColor, height: 1),
                pw.SizedBox(height: 16),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'تم الإنشاء آلياً بواسطة تطبيق StockFlow',
                      style: pw.TextStyle(fontSize: 11, color: gray),
                    ),
                    pw.Text(
                      '© 2026 StockFlow Solutions. All rights reserved.',
                      style: pw.TextStyle(fontSize: 11, color: gray),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );

    try {
      final pdfBytes = await doc.save();
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'invoice_$invoiceId.pdf',
      );
    } catch (error, stackTrace) {
      debugPrint('PDF Export Error: $error');
      debugPrint('StackTrace: $stackTrace');
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('خطأ'),
          content: Text('حدث خطأ أثناء تصدير الفاتورة: $error'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('موافق'))],
        ),
      );
    }
  }

  Future<void> _handleDeleteInvoice() async {
    if (invoice == null) return;
    final invoiceId = invoice!['id'] as int;

    if (!mounted) return;
    final navigator = Navigator.of(context);
    final router = GoRouter.of(context);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: const Text('هل تريد حذف هذه الفاتورة؟ سيتم إستعادة المخزون'),
        actions: [
          TextButton(
            onPressed: () => navigator.pop(),
            child: const Text('إلغاء', style: TextStyle(color: Color(0xFF414755))),
          ),
          TextButton(
            onPressed: () async {
              navigator.pop();
              final db = await initDatabase();
              await deleteInvoiceWithRestore(db, invoiceId);
              if (mounted) {
                router.go('/tabs/history');
              }
            },
            child: const Text('حذف', style: TextStyle(color: Color(0xFFba1a1a))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'تفاصيل الفاتورة',
              onBackPress: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/tabs');
              }
            },
            ),
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),
          ],
        ),
      );
    }

    if (invoice == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFfaf9fe),
        body: Column(
          children: [
            TopBar(
              title: 'تفاصيل الفاتورة',
              onBackPress: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/tabs');
              }
            },
            ),
            Expanded(
              child: Center(
                child: Text(
                  'الفاتورة غير موجودة',
                  style: TextStyle(
                    fontSize: 16,
                    color: const Color(0xFFba1a1a),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isWarehouse = invoice!['type'] == 'warehouse_in' || invoice!['type'] == 'warehouse_out';
    final items = invoice!['items'] as List<dynamic>;

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Column(
        children: [
          TopBar(
            title: 'تفاصيل الفاتورة',
            onBackPress: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/tabs');
              }
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(left: 16, right: 16, top: 16, bottom: 24),
              child: Center(
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              offset: const Offset(0, 2),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            _buildInfoRow('رقم الفاتورة', invoice!['id'].toString()),
                            _buildInfoRow('النوع', _getInvoiceTypeLabel(invoice!['type'])),
                            _buildInfoRow('الجهة', invoice!['contact_name'] ?? 'بدون جهة'),
                            _buildInfoRow('التاريخ', _formatDate(invoice!['created_at'])),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              offset: const Offset(0, 2),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Text(
                              'امسح للاسترجاع',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF414755),
                              ),
                            ),
                            const SizedBox(height: 12),
                            QrImageView(
                              data: 'INV-${invoice!['id']}',
                              version: QrVersions.auto,
                              size: 120,
                              eyeStyle: const QrEyeStyle(
                                eyeShape: QrEyeShape.square,
                                color: Color(0xFF0058bc),
                              ),
                              dataModuleStyle: const QrDataModuleStyle(
                                dataModuleShape: QrDataModuleShape.square,
                                color: Color(0xFF0058bc),
                              ),
                              backgroundColor: Colors.white,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'INV-${invoice!['id']}',
                              style: TextStyle(
                                fontSize: 12,
                                color: const Color(0xFF717785),
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'المنتجات',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1a1b1f),
                              ),
                              textAlign: TextAlign.right,
                            ),
                            const SizedBox(height: 12),
                            ...items.map(
                              (item) => Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.08),
                                      offset: const Offset(0, 2),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: Row(
                                  textDirection: TextDirection.rtl,
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            item['product_name'] as String,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF1a1b1f),
                                            ),
                                          ),
                                          if (!isWarehouse)
                                            Padding(
                                              padding: const EdgeInsets.only(top: 4),
                                              child: Text(
                                                '${(item['unit_price'] as num).toStringAsFixed(2)} ر.س / وحدة',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: const Color(0xFF717785),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'x${item['quantity']}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: const Color(0xFF414755),
                                          ),
                                        ),
                                        if (!isWarehouse)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 4),
                                            child: Text(
                                              '${(item['total'] as num).toStringAsFixed(2)} ر.س',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF0058bc),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isWarehouse)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                offset: const Offset(0, 2),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: Row(
                            textDirection: TextDirection.rtl,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'الإجمالي الكلي',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF414755),
                                ),
                              ),
                              Text(
                                '${(invoice!['total'] as num).toStringAsFixed(2)} ر.س',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF0058bc),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (invoice!['notes'] != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                offset: const Offset(0, 2),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'ملاحظات',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF414755),
                                ),
                                textAlign: TextAlign.right,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                invoice!['notes'] as String,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: const Color(0xFF1a1b1f),
                                ),
                                textAlign: TextAlign.right,
                              ),
                            ],
                          ),
                        ),
                      _buildButton(
                        'رجوع للرئيسية',
                        const Color(0xFF0058bc),
                        () => context.go('/tabs'),
                      ),
                      _buildButton(
                        'تصدير PDF 📄',
                        const Color(0xFF006e28),
                        _handleExportPDF,
                      ),
                      if (invoice!['status'] == 'completed' && !isWarehouse)
                        _buildButton(
                          'استرجاع بضاعة 🔄',
                          const Color(0xFF894d00),
                          () => context.go('/invoice/return/${invoice!['id']}'),
                        ),
                      _buildButton(
                        'حذف الفاتورة',
                        const Color(0xFFba1a1a),
                        _handleDeleteInvoice,
                        isLast: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        textDirection: TextDirection.rtl,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: const Color(0xFF414755),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1a1b1f),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButton(String text, Color color, VoidCallback onTap, {bool isLast = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: EdgeInsets.only(bottom: isLast ? 32 : 16),
        padding: const EdgeInsets.symmetric(vertical: 14),
        width: double.infinity,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: Text(
          text,
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

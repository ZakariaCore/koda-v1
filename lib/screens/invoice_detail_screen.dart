import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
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

    final html = '''
      <!DOCTYPE html>
      <html dir="rtl" lang="ar">
      <head>
        <meta charset="utf-8"/>
        <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
        <title>StockFlow Invoice #$invoiceId</title>
        <link href="https://fonts.googleapis.com/css2?family=Cairo:wght@400;500;600;700&family=Tajawal:wght@500;700&family=JetBrains+Mono:wght@500;700&display=swap" rel="stylesheet"/>
        <style>
          * { margin: 0; padding: 0; box-sizing: border-box; }
          body { font-family: 'Cairo', sans-serif; background: white; color: #1e293b; direction: rtl; -webkit-print-color-adjust: exact; }
          .page { max-width: 800px; margin: 0 auto; padding: 40px 32px; display: flex; flex-direction: column; min-height: 297mm; }

          /* HEADER */
          header { display: flex; justify-content: space-between; align-items: flex-start; border-bottom: 1px solid #E2E8F0; padding-bottom: 32px; margin-bottom: 32px; }
          .brand h1 { font-family: 'Tajawal', sans-serif; font-size: 28px; font-weight: 800; color: #002B5B; letter-spacing: -0.5px; }
          .brand p { font-size: 13px; color: #5B6B79; margin-top: 4px; }
          .inv-box { display: flex; align-items: center; gap: 12px; background: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 12px; padding: 12px 16px; }
          .inv-box img { width: 56px; height: 56px; object-fit: contain; }
          .inv-info { display: flex; flex-direction: column; align-items: flex-start; direction: ltr; }
          .inv-info span:first-child { font-size: 10px; font-weight: 700; color: #5B6B79; text-transform: uppercase; letter-spacing: 0.08em; }
          .inv-info span:last-child { font-family: 'JetBrains Mono', monospace; font-size: 15px; font-weight: 700; color: #002B5B; }
          .inv-date { font-size: 11px; color: #5B6B79; margin-top: 6px; text-align: left; direction: ltr; }

          /* META CARDS */
          .meta-grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px; margin-bottom: 32px; }
          .meta-card { border-radius: 12px; padding: 14px 16px; border: 1px solid #E2E8F0; background: #F8FAFC; }
          .meta-card.status { background: rgba(0,168,107,0.05); border-color: rgba(0,168,107,0.2); }
          .meta-label { font-size: 10px; font-weight: 700; color: #5B6B79; margin-bottom: 6px; }
          .meta-value { font-size: 14px; font-weight: 700; color: #002B5B; }
          .meta-value.green { color: #00A86B; display: flex; align-items: center; gap: 6px; }
          .dot { width: 7px; height: 7px; border-radius: 50%; background: #00A86B; display: inline-block; }

          /* TABLE */
          .table-wrap { border: 1px solid #E2E8F0; border-radius: 12px; overflow: hidden; margin-bottom: 32px; }
          table { width: 100%; border-collapse: collapse; font-size: 13px; }
          thead tr { background: #002B5B; color: white; }
          thead th { padding: 12px 18px; font-weight: 600; border-bottom: 1px solid #E2E8F0; }
          thead th:first-child { text-align: right; }
          thead th:not(:first-child) { text-align: center; }
          thead th:last-child, thead th:nth-child(3) { text-align: left; direction: ltr; }
          tbody tr:nth-child(odd) { background: #ffffff; }
          tbody tr:nth-child(even) { background: #F8FAFC; }
          tbody tr { border-bottom: 1px solid #E2E8F0; }
          tbody td { padding: 13px 18px; border-left: 1px solid #E2E8F0; }
          tbody td:first-child { text-align: right; font-weight: 600; color: #002B5B; border-left: 1px solid #E2E8F0; }
          tbody td:nth-child(2) { text-align: center; font-family: 'JetBrains Mono', monospace; font-weight: 600; }
          tbody td:nth-child(3), tbody td:nth-child(4) { text-align: left; direction: ltr; font-family: 'JetBrains Mono', monospace; }
          tbody td:nth-child(4) { font-weight: 700; color: #002B5B; }

          /* TOTALS */
          .totals-wrap { display: flex; justify-content: flex-start; margin-top: auto; margin-bottom: 32px; }
          .total-box { background: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 12px; padding: 16px 20px; width: 260px; font-size: 12px; }
          .total-row { display: flex; justify-content: space-between; align-items: center; margin-bottom: 8px; direction: ltr; }
          .total-row span:last-child { direction: rtl; color: #5B6B79; }
          .total-divider { height: 1px; background: #E2E8F0; margin: 8px 0; }
          .total-final { display: flex; justify-content: space-between; align-items: center; direction: ltr; }
          .total-final .amount { font-family: 'JetBrains Mono', monospace; font-size: 15px; font-weight: 800; color: #002B5B; }
          .total-final .label { font-size: 13px; font-weight: 700; color: #002B5B; direction: rtl; }

          /* NOTES */
          .notes { background: #F8FAFC; border: 1px solid #E2E8F0; border-radius: 10px; padding: 14px 16px; margin-bottom: 24px; }
          .notes-label { font-size: 10px; font-weight: 700; color: #5B6B79; margin-bottom: 6px; }
          .notes-text { font-size: 13px; color: #334155; line-height: 1.7; }

          /* FOOTER */
          footer { border-top: 1px solid #E2E8F0; padding-top: 16px; display: flex; justify-content: space-between; font-size: 10px; color: #5B6B79; margin-top: auto; }
          footer strong { color: #002B5B; }
        </style>
      </head>
      <body>
      <div class="page">

        <header>
          <div class="brand">
            <h1>STOCKFLOW</h1>
            <p>فاتورة ضريبية مبسطة</p>
          </div>
          <div style="display:flex; flex-direction:column; align-items:flex-end; gap:6px;">
            <div class="inv-box">
              <img src="https://api.qrserver.com/v1/create-qr-code/?size=120x120&data=INV-$invoiceId" alt="QR"/>
              <div class="inv-info">
                <span>Invoice No.</span>
                <span>INV-${invoiceId.toString().padLeft(4, '0')}</span>
              </div>
            </div>
            <p class="inv-date">تاريخ الإصدار: ${_formatDate(createdAt)}</p>
          </div>
        </header>

        <div class="meta-grid">
          <div class="meta-card status">
            <div class="meta-label">حالة الفاتورة</div>
            <div class="meta-value green"><span class="dot"></span>${status == 'completed' ? 'مدفوعة ومكتملة' : 'مسودة'}</div>
          </div>
          <div class="meta-card">
            <div class="meta-label">العميل / الجهة</div>
            <div class="meta-value">${contactName ?? 'بدون جهة'}</div>
          </div>
          <div class="meta-card">
            <div class="meta-label">نوع الفاتورة</div>
            <div class="meta-value">${_getInvoiceTypeLabel(type)}</div>
          </div>
        </div>

        <div class="table-wrap">
          <table>
            <thead>
              <tr>
                <th>وصف البند / المنتج</th>
                <th>الكمية</th>
                ${!isWarehouse ? '<th>سعر الوحدة</th><th>الإجمالي</th>' : ''}
              </tr>
            </thead>
            <tbody>
              ${items.map((item) {
                final productName = item['product_name'];
                final quantity = item['quantity'];
                final unitPrice = item['unit_price'] as num;
                final totalItem = item['total'] as num;
                return '''
                  <tr>
                    <td>$productName</td>
                    <td>$quantity</td>
                    ${!isWarehouse ? '''<td>\$ ${unitPrice.toStringAsFixed(2)}</td><td>\$ ${totalItem.toStringAsFixed(2)}</td>''' : ''}
                  </tr>
                ''';
              }).join('')}
            </tbody>
          </table>
        </div>

        ${notes != null ? '''
        <div class="notes">
          <div class="notes-label">ملاحظات</div>
          <div class="notes-text">$notes</div>
        </div>''' : ''}

        ${!isWarehouse ? '''
        <div class="totals-wrap">
          <div class="total-box">
            <div class="total-row">
              <span style="font-family:monospace; font-weight:600;">\$ ${total.toStringAsFixed(2)}</span>
              <span>المجموع الفرعي</span>
            </div>
            <div class="total-row" style="padding-bottom:8px; border-bottom:1px solid #E2E8F0;">
              <span style="font-family:monospace; color:#94a3b8;">\$ 0.00</span>
              <span>الضريبة (%0)</span>
            </div>
            <div class="total-divider"></div>
            <div class="total-final">
              <span class="amount">\$ ${total.toStringAsFixed(2)}</span>
              <span class="label">الإجمالي المستحق</span>
            </div>
          </div>
        </div>''' : ''}

        <footer>
          <span>تم الإنشاء آلياً بواسطة تطبيق <strong>StockFlow</strong></span>
          <span dir="ltr">© 2026 StockFlow Solutions. All rights reserved.</span>
        </footer>

      </div>
      </body>
      </html>
    ''';

    try {
      // ignore: deprecated_member_use
      final pdfBytes = await Printing.convertHtml(
        format: const PdfPageFormat(
          210 * PdfPageFormat.mm,
          297 * PdfPageFormat.mm,
          marginAll: 0,
        ),
        html: html,
      );
      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'invoice_$invoiceId.pdf',
      );
    } catch (error) {
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('خطأ'),
          content: const Text('حدث خطأ أثناء تصدير الفاتورة'),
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

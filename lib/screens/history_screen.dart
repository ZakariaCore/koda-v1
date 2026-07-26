import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:provider/provider.dart';
import '../db/database.dart';
import '../db/queries/invoices.dart';
import '../types/invoice.dart';
import '../widgets/top_bar.dart';
import '../widgets/drawer.dart';
import '../state/app_state.dart';

typedef FilterType = String;

class DateGroup {
  final String key;
  final String label;
  final List<InvoiceWithContact> invoices;

  DateGroup({
    required this.key,
    required this.label,
    required this.invoices,
  });
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<InvoiceWithContact> _invoices = [];
  List<InvoiceWithContact> _filteredInvoices = [];
  String _searchQuery = '';
  FilterType _filterType = 'all';
  String _dateFilter = '';
  bool _isDrawerOpen = false;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    if (appState.activeProfile != null) {
      _loadInvoices();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.watch<AppState>();
    if (appState.activeProfile != null) {
      _loadInvoices();
    }
  }

  Future<void> _loadInvoices() async {
    final appState = context.read<AppState>();
    if (appState.activeProfile == null) return;
    final db = await initDatabase();
    final invoiceMaps = await getAllInvoices(db, appState.activeProfile!.id);
    setState(() {
      _invoices = invoiceMaps.map((map) => InvoiceWithContact.fromMap(map)).toList();
    });
  }

  String _formatDate(String dateString) {
    final date = DateTime.parse(dateString);
    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);

    final isToday = DateTime(date.year, date.month, date.day) == DateTime(today.year, today.month, today.day);
    final isYesterday = DateTime(date.year, date.month, date.day) == DateTime(yesterday.year, yesterday.month, yesterday.day);

    if (isToday) return 'اليوم';
    if (isYesterday) return 'أمس';
    
    return DateFormat.yMMMMd('ar-SA').format(date);
  }

  String _formatTime(String dateString) {
    final date = DateTime.parse(dateString);
    return DateFormat.jm('ar-SA').format(date);
  }

  String _getDateKey(String dateString) {
    final date = DateTime.parse(dateString);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  String _getInvoiceTypeLabel(String type) {
    switch (type) {
      case 'cash_sale':
      case 'credit_sale':
        return 'صرف بضاعة';
      case 'cash_purchase':
      case 'credit_purchase':
        return 'توريد مخزني';
      case 'warehouse_in':
        return 'دخول بضاعة';
      case 'warehouse_out':
        return 'خروج بضاعة';
      default:
        return '';
    }
  }

  String _getInvoiceTypeColor(String type) {
    switch (type) {
      case 'cash_sale':
      case 'credit_sale':
        return '#894d00';
      case 'cash_purchase':
      case 'credit_purchase':
        return '#006e28';
      case 'warehouse_in':
        return '#0058bc';
      case 'warehouse_out':
        return '#006e28';
      default:
        return '#0058bc';
    }
  }

  bool _isCredit(String type) {
    return type == 'credit_sale' || type == 'credit_purchase';
  }

  List<DateGroup> _groupInvoicesByDate(List<InvoiceWithContact> invoiceList) {
    final groups = <String, List<InvoiceWithContact>>{};
    
    for (final invoice in invoiceList) {
      final key = _getDateKey(invoice.createdAt);
      if (!groups.containsKey(key)) {
        groups[key] = [];
      }
      groups[key]!.add(invoice);
    }

    return groups.entries.map((entry) {
      return DateGroup(
        key: entry.key,
        label: _formatDate(entry.value.first.createdAt),
        invoices: entry.value,
      );
    }).toList();
  }

  void _applyFilters() {
    var filtered = List<InvoiceWithContact>.from(_invoices);

    if (_searchQuery.trim().isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      filtered = filtered.where((invoice) => 
        invoice.contactName?.toLowerCase().contains(query) ?? false
      ).toList();
    }

    if (_filterType != 'all') {
      switch (_filterType) {
        case 'purchase':
          filtered = filtered.where((invoice) => 
            invoice.type == 'cash_purchase' || invoice.type == 'credit_purchase'
          ).toList();
          break;
        case 'sale':
          filtered = filtered.where((invoice) => 
            invoice.type == 'cash_sale' || invoice.type == 'credit_sale'
          ).toList();
          break;
        case 'return':
          filtered = [];
          break;
      }
    }

    if (_dateFilter.trim().isNotEmpty) {
      filtered = filtered.where((invoice) => 
        _getDateKey(invoice.createdAt) == _dateFilter
      ).toList();
    }

    setState(() {
      _filteredInvoices = filtered;
    });
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _applyFilters();
  }

  @override
  Widget build(BuildContext context) {
    final dateGroups = _groupInvoicesByDate(_filteredInvoices);

    return Scaffold(
      backgroundColor: const Color(0xFFfaf9fe),
      body: Stack(
        children: [
          Column(
            children: [
              TopBar(
                title: "السجل",
                onMenuPress: () => setState(() => _isDrawerOpen = true),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(left: 16, right: 16, top: 64, bottom: 32),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 448),
                      child: Column(
                        children: [
                          // Search Container
                          Container(
                            margin: const EdgeInsets.only(bottom: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                // Search Row
                                Stack(
                                  alignment: Alignment.centerRight,
                                  children: [
                                    Row(
                                      textDirection: TextDirection.rtl,
                                      children: [
                                        Expanded(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEBEEF2),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            padding: const EdgeInsets.only(
                                              left: 16,
                                              right: 48,
                                              top: 12,
                                              bottom: 12,
                                            ),
                                            child: TextField(
                                              style: const TextStyle(
                                                fontSize: 14,
                                                color: Color(0xFF1a1b1f),
                                              ),
                                              textAlign: TextAlign.right,
                                              decoration: const InputDecoration.collapsed(
                                                hintText: "البحث حسب اسم الجهة...",
                                              ),
                                              onChanged: (value) {
                                                setState(() {
                                                  _searchQuery = value;
                                                });
                                                _applyFilters();
                                              },
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width:12),
                                        GestureDetector(
                                          onTap: () {},
                                          child: Container(
                                            width:48,
                                            height:48,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFEBEEF2),
                                              borderRadius: BorderRadius.circular(12),
                                            ),
                                            child: const Center(child: Text('📅', style: TextStyle(fontSize:20))),
                                          ),
                                        ),
                                      ],
                                    ),
                                    // Search Icon
                                    Positioned(
                                      right: 16,
                                      child: const Text('👥', style: TextStyle(fontSize:20, color: Color(0xFF717786))),
                                    ),
                                  ],
                                ),
                                if (_dateFilter.isNotEmpty)
                                  Container(
                                    margin: const EdgeInsets.only(top:8),
                                    padding: const EdgeInsets.symmetric(horizontal:8),
                                    child: Row(
                                      textDirection: TextDirection.rtl,
                                      children: [
                                        Text(_dateFilter, style: const TextStyle(fontSize:14, color: Color(0xFF414755))),
                                        const SizedBox(width:8),
                                        GestureDetector(
                                          onTap: () => setState(() {
                                            _dateFilter = '';
                                            _applyFilters();
                                          }),
                                          child: const Text('✕', style: TextStyle(fontSize:20, color: Color(0xFF717786))),
                                        )
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // Chips
                          Container(
                            margin: const EdgeInsets.only(bottom:24),
                            height:36,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              reverse:true,
                              children: [
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _filterType = 'all';
                                    _applyFilters();
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal:16, vertical:8),
                                    margin: const EdgeInsets.only(left:8),
                                    decoration: BoxDecoration(
                                      color: _filterType == 'all' ? const Color(0xFF0058bc) : const Color(0xFFe3e2e7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'الكل',
                                      style: TextStyle(
                                        fontSize:12,
                                        fontWeight: FontWeight.w500,
                                        color: _filterType == 'all' ? const Color(0xffffffff) : const Color(0xFF414755),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _filterType = 'purchase';
                                    _applyFilters();
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal:16, vertical:8),
                                    margin: const EdgeInsets.only(left:8),
                                    decoration: BoxDecoration(
                                      color: _filterType == 'purchase' ? const Color(0xFF0058bc) : const Color(0xFFe3e2e7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'توريد',
                                      style: TextStyle(
                                        fontSize:12,
                                        fontWeight: FontWeight.w500,
                                        color: _filterType == 'purchase' ? const Color(0xffffffff) : const Color(0xFF414755),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _filterType = 'sale';
                                    _applyFilters();
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal:16, vertical:8),
                                    margin: const EdgeInsets.only(left:8),
                                    decoration: BoxDecoration(
                                      color: _filterType == 'sale' ? const Color(0xFF0058bc) : const Color(0xFFe3e2e7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'صرف',
                                      style: TextStyle(
                                        fontSize:12,
                                        fontWeight: FontWeight.w500,
                                        color: _filterType == 'sale' ? const Color(0xffffffff) : const Color(0xFF414755),
                                      ),
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => setState(() {
                                    _filterType = 'return';
                                    _applyFilters();
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal:16, vertical:8),
                                    margin: const EdgeInsets.only(left:8),
                                    decoration: BoxDecoration(
                                      color: _filterType == 'return' ? const Color(0xFF0058bc) : const Color(0xFFe3e2e7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'مرتجع',
                                      style: TextStyle(
                                        fontSize:12,
                                        fontWeight: FontWeight.w500,
                                        color: _filterType == 'return' ? const Color(0xffffffff) : const Color(0xFF414755),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Timeline
                          if (dateGroups.isNotEmpty)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final group in dateGroups)
                                  Container(
                                    margin: const EdgeInsets.only(bottom:24),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Container(
                                          margin: const EdgeInsets.only(bottom:16),
                                          child: Row(
                                            textDirection: TextDirection.rtl,
                                            children: [
                                              Container(
                                                width:48,
                                                height:48,
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFd8e2ff),
                                                  borderRadius: BorderRadius.circular(24),
                                                ),
                                                child: const Center(child: Text('📅', style: TextStyle(fontSize:24))),
                                              ),
                                              const SizedBox(width:12),
                                              Text(
                                                group.label,
                                                style: const TextStyle(
                                                  fontSize:17,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF1a1b1f),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.only(right:48),
                                          child: Column(
                                            children: [
                                              for (final invoice in group.invoices)
                                                GestureDetector(
                                                  onTap: () => context.go('/invoice/${invoice.id}'),
                                                  child: Container(
                                                    margin: const EdgeInsets.only(bottom:16),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFFffffff),
                                                      borderRadius: BorderRadius.circular(12),
                                                      boxShadow: const [
                                                        BoxShadow(
                                                          color: Color(0x14000000),
                                                          blurRadius:8,
                                                          offset: Offset(0,2),
                                                        ),
                                                      ],
                                                      border: Border(
                                                        right: _isCredit(invoice.type) 
                                                          ? BorderSide(
                                                              width:4, 
                                                              color: const Color(0xFF894d00),
                                                            ) 
                                                          : BorderSide.none,
                                                      ),
                                                    ),
                                                    padding: const EdgeInsets.all(16),
                                                    child: Row(
                                                      textDirection: TextDirection.rtl,
                                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                      children: [
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment: CrossAxisAlignment.end,
                                                            children: [
                                                              const Text(
                                                                'الجهة',
                                                                style: TextStyle(
                                                                  fontSize:11,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: Color(0xFF717786),
                                                                ),
                                                              ),
                                                              const SizedBox(height:4),
                                                              Text(
                                                                invoice.contactName ?? 'بدون جهة',
                                                                style: const TextStyle(
                                                                  fontSize:14,
                                                                  fontWeight: FontWeight.w700,
                                                                  color: Color(0xFF1a1b1f),
                                                                ),
                                                              ),
                                                              const SizedBox(height:8),
                                                              Row(
                                                                textDirection: TextDirection.rtl,
                                                                children: [
                                                                  Container(
                                                                    padding: const EdgeInsets.symmetric(horizontal:8, vertical:2),
                                                                    decoration: BoxDecoration(
                                                                      color: Color(
                                                                        int.parse(_getInvoiceTypeColor(invoice.type).replaceFirst('#', '0xff')) + 0x20000000,
                                                                      ),
                                                                      borderRadius: BorderRadius.circular(999),
                                                                    ),
                                                                    child: Text(
                                                                      _getInvoiceTypeLabel(invoice.type),
                                                                      style: TextStyle(
                                                                        fontSize:10,
                                                                        fontWeight: FontWeight.w600,
                                                                        color: Color(
                                                                          int.parse(_getInvoiceTypeColor(invoice.type).replaceFirst('#', '0xff')),
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width:8),
                                                                  Text(
                                                                    _formatTime(invoice.createdAt),
                                                                    style: const TextStyle(
                                                                      fontSize:11,
                                                                      fontWeight: FontWeight.w600,
                                                                      color: Color(0xFF717786),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            if (invoice.type != 'warehouse_in' && invoice.type != 'warehouse_out') ...[
                                                              const Text(
                                                                'المبلغ الإجمالي',
                                                                style: TextStyle(
                                                                  fontSize:11,
                                                                  fontWeight: FontWeight.w600,
                                                                  color: Color(0xFF717786),
                                                                ),
                                                              ),
                                                              const SizedBox(height:4),
                                                              Text(
                                                                '${invoice.total.toStringAsFixed(2)} ر.س',
                                                                style: const TextStyle(
                                                                  fontSize:17,
                                                                  fontWeight: FontWeight.w700,
                                                                  color: Color(0xFF0058bc),
                                                                ),
                                                              ),
                                                            ],
                                                            const SizedBox(height:4),
                                                            Text(
                                                              invoice.status == 'completed' ? 'مكتمل' : 'مسودة',
                                                              style: TextStyle(
                                                                fontSize:11,
                                                                fontWeight: FontWeight.w500,
                                                                color: Color(
                                                                  int.parse(_getInvoiceTypeColor(invoice.type).replaceFirst('#', '0xff')),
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
                                      ],
                                    ),
                                  ),
                              ],
                            )
                          else
                            Container(
                              padding: const EdgeInsets.all(32),
                              child: const Text(
                                "لا توجد فواتير",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize:16,
                                  color: Color(0xFF717786),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          AppDrawer(
            activeScreen: 'history',
            isOpen: _isDrawerOpen,
            onClose: () => setState(() => _isDrawerOpen = false),
          ),
        ],
      ),
    );
  }
}

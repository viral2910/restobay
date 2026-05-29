import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../pos/new_order_screen.dart';
import '../../utils/safe_convert.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});
  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _loading = true;
  String? _statusFilter;
  final _search = TextEditingController();
  final _statuses = [
    'draft',
    'confirmed',
    'in_progress',
    'ready',
    'completed',
    'cancelled'
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _search.addListener(_filter);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await _api.getOrders(status: _statusFilter);
      _orders = List<Map<String, dynamic>>.from(asList(res));
      _filter();
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  void _filter() {
    var list = _orders.toList();
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty)
      list = list
          .where((o) =>
              (o['invoice_no']?.toString() ??
                      o['order_number']?.toString() ??
                      '')
                  .toLowerCase()
                  .contains(q) ||
              (o['customer']?['name']?.toString() ?? '')
                  .toLowerCase()
                  .contains(q))
          .toList();
    setState(() => _filtered = list);
  }

  Future<void> _updateStatus(Map<String, dynamic> order, String status) async {
    try {
      await _api.updateOrderStatus((toIntOrNull(order['id']) ?? 0), status);
      await _load();
    } catch (e) {
      _showErr('$e');
    }
  }

  Future<void> _deleteOrder(Map<String, dynamic> order) async {
    if (await confirmDelete(
        context, order['invoice_no']?.toString() ?? '#${order['id']}')) {
      try {
        await (order['id']) ?? 0;
        await _load();
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _viewOrder(Map<String, dynamic> order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _OrderDetail(
          order: order,
          onStatusChange: (s) => _updateStatus(order, s),
          onReload: _load),
    );
  }

  void _showErr(String msg) => ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.red));

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    return Scaffold(
      
      appBar: AppBar(title: Text('Orders'), actions: [
        IconButton(icon:  Icon(Icons.refresh), onPressed: _load)
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const NewOrderScreen()))
            .then((_) => _load()),
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New Order', style: TextStyle(color: Colors.white)),
      ),
      body: Column(children: [
        Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            AppSearchBar(
                controller: _search,
                hint: 'Search by invoice or customer…',
                onClear: () {
                  _search.clear();
                  _filter();
                }),
            SizedBox(height: 8),
            SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  _Chip(
                      label: 'All',
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                      selected: _statusFilter == null,
                      onTap: () {
                        setState(() => _statusFilter = null);
                        _load();
                      }),
                  ..._statuses.map((s) => _Chip(
                      label: s.replaceAll('_', ' ').toUpperCase(),
                      color: AppColors.statusColor(s),
                      selected: _statusFilter == s,
                      onTap: () {
                        setState(() => _statusFilter = s);
                        _load();
                      })),
                ])),
          ]),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _filtered.isEmpty
                  ? const EmptyState(
                      message: 'No orders found',
                      icon: Icons.receipt_long_outlined)
                  : ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: _filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final o = _filtered[i];
                        final invoiceNo =
                            o['invoice_no']?.toString() ?? '#${o['id']}';
                        final tableNo =
                            o['table']?['table_number']?.toString() ??
                                o['table']?['name']?.toString() ??
                                'Takeaway';
                        final customerName = o['customer']?['name']?.toString();
                        final total = toDouble(o['total_amount'] ??
                            o['total'] ??
                            o['grand_total'] ??
                            0);
                        final status = o['status']?.toString() ?? 'draft';
                        return GestureDetector(
                          onTap: () => _viewOrder(o),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Theme.of(context).dividerColor)),
                            child: Row(children: [
                              Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                      color: AppTheme.primary.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10)),
                                  child: Icon(Icons.receipt_long,
                                      color: AppTheme.primary, size: 20)),
                               SizedBox(width: 12),
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(invoiceNo,
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: Theme.of(context).colorScheme.onSurface)),
                                    Text(
                                        '${(o['order_type']?.toString() ?? '').replaceAll('_', ' ')} · $tableNo${customerName != null ? ' · $customerName' : ''}',
                                        style: TextStyle(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                            fontSize: 12)),
                                  ])),
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text('₹${fmt.format(total)}',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: Theme.of(context).colorScheme.onSurface)),
                                    const SizedBox(height: 4),
                                    StatusBadge(status),
                                  ]),
                              PopupMenuButton<String>(
                                onSelected: (v) {
                                  if (v == 'delete')
                                    _deleteOrder(o);
                                  else
                                    _updateStatus(o, v);
                                },
                                itemBuilder: (_) => [
                                  ..._statuses.where((s) => s != status).map(
                                      (s) => PopupMenuItem(
                                          value: s,
                                          child: ListTile(
                                              leading: Icon(Icons.circle,
                                                  color:
                                                      AppColors.statusColor(s),
                                                  size: 12),
                                              title: Text(
                                                  s
                                                      .replaceAll('_', ' ')
                                                      .toUpperCase(),
                                                  style: const TextStyle(
                                                      fontSize: 12)),
                                              dense: true))),
                                  const PopupMenuItem(
                                      value: 'delete',
                                      child: ListTile(
                                          leading: Icon(Icons.delete_outline,
                                              color: AppTheme.red),
                                          title: Text('Delete',
                                              style: TextStyle(
                                                  color: AppTheme.red)),
                                          dense: true)),
                                ],
                              ),
                            ]),
                          ),
                        );
                      }),
        ),
      ]),
    );
  }
}

class _OrderDetail extends StatefulWidget {
  final Map<String, dynamic> order;
  final ValueChanged<String> onStatusChange;
  final VoidCallback onReload;
  const _OrderDetail(
      {required this.order,
      required this.onStatusChange,
      required this.onReload});
  @override
  State<_OrderDetail> createState() => _OrderDetailState();
}

class _OrderDetailState extends State<_OrderDetail> {
  final _api = ApiService.instance;
  List<dynamic> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _api.getOrder((toIntOrNull(widget.order['id']) ?? 0));
      final full = asMap(res);
      _items =
          full['items'] ?? full['order_items'] ?? widget.order['items'] ?? [];
    } catch (_) {
      _items = widget.order['items'] ?? [];
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    final o = widget.order;
    final status = o['status']?.toString() ?? 'draft';
    final nextMap = {
      'draft': 'confirmed',
      'confirmed': 'in_progress',
      'in_progress': 'ready',
      'ready': 'completed'
    };
    final next = nextMap[status];

    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      expand: false,
      builder: (_, ctrl) => SingleChildScrollView(
        controller: ctrl,
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor,
                      borderRadius: BorderRadius.circular(2)))),
          SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(o['invoice_no']?.toString() ?? '#${o['id']}',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            StatusBadge(status),
          ]),
           SizedBox(height: 4),
          Text(
              '${(o['order_type']?.toString() ?? '').replaceAll('_', ' ').toUpperCase()} · Table: ${o['table']?['table_number'] ?? 'N/A'}',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13)),
          if (o['customer'] != null)
            Text('Customer: ${o['customer']['name']}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
          SizedBox(height: 16),
           Divider(),
          const Text('Items',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 8),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_items.isEmpty)
            Text('No items', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)))
          else
            ..._items.map((item) {
              final it = item as Map;
              final name = it['name']?.toString() ??
                  it['menu_item']?['name']?.toString() ??
                  '';
              final qty = toInt(it['quantity']);
              // API may return price under different keys
              // unit_price = base price per item (from receipt.blade.php)
              // line_total = unit_price × qty + addons (already computed by API)
              final unitPrice = toDouble(it['unit_price'] ??
                  it['base_price'] ??
                  it['price'] ??
                  it['rate'] ??
                  it['menu_item']?['price'] ??
                  0);
              final lineTotal =
                  toDouble(it['line_total'] ?? it['subtotal'] ?? 0);
              // prefer line_total if available (includes addons), else compute
              final price =
                  lineTotal > 0 ? lineTotal / (qty > 0 ? qty : 1) : unitPrice;
              // Addons from API: item['addons'] array with name, quantity, price
              final addons = List<Map<String, dynamic>>.from(
                  (it['addons'] as List? ?? [])
                      .whereType<Map>()
                      .map((a) => Map<String, dynamic>.from(a as Map)));
              final addonTotal = addons.fold(
                  0.0,
                  (s, a) =>
                      s + toDouble(a['price']) * toInt(a['quantity'] ?? 1));

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                                color: AppTheme.primary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6)),
                            child: Center(
                                child: Text('$qty',
                                    style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.primary)))),
                        SizedBox(width: 10),
                        Expanded(
                            child: Text(name,
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontWeight: FontWeight.w600))),
                        Text(
                            '₹${fmt.format(lineTotal > 0 ? lineTotal : price * qty)}',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                      // Addons
                      if (addons.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        ...addons.map((addon) {
                          final addonName = addon['addon_name']?.toString() ??
                              addon['name']?.toString() ??
                              '';
                          final addonQty = toInt(addon['quantity'] ?? 1);
                          final addonPrice = toDouble(addon['price']);
                          return Padding(
                            padding: const EdgeInsets.only(left: 34, bottom: 2),
                            child: Row(children: [
                              const Icon(Icons.add,
                                  size: 10, color: AppTheme.accent),
                              const SizedBox(width: 4),
                              Expanded(
                                  child: Text(
                                addonQty > 1
                                    ? '$addonName ×$addonQty'
                                    : addonName,
                                style: const TextStyle(
                                    color: AppTheme.accent, fontSize: 11),
                              )),
                              if (addonPrice > 0)
                                Text('+₹${fmt.format(addonPrice * addonQty)}',
                                    style: const TextStyle(
                                        color: AppTheme.accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600)),
                            ]),
                          );
                        }),
                      ],
                    ]),
              );
            }),
          const Divider(),
          _SummaryRow('Subtotal',
              '₹${fmt.format(toDouble(o['subtotal'] ?? o['sub_total'] ?? o['subtotal_amount'] ?? 0))}'),
          _SummaryRow('Tax',
              '₹${fmt.format(toDouble(o['tax_amount'] ?? o['tax'] ?? o['total_tax'] ?? 0))}'),
          if ((o['discount'] as num? ?? 0) > 0)
            _SummaryRow('Discount', '-₹${fmt.format(o['discount'] ?? 0)}',
                color: AppTheme.red),
          const Divider(),
          _SummaryRow('Total',
              '₹${fmt.format(toDouble(o['total_amount'] ?? o['total'] ?? o['grand_total'] ?? 0))}',
              bold: true),
          const SizedBox(height: 20),
          if (next != null)
            SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    widget.onStatusChange(next);
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(
                      'Mark as ${next.replaceAll('_', ' ').toUpperCase()}'),
                )),
          if (status != 'cancelled' && status != 'completed')
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () {
                        widget.onStatusChange('cancelled');
                        Navigator.pop(context);
                      },
                      style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.red,
                          side: const BorderSide(color: AppTheme.red)),
                      child: const Text('Cancel Order'),
                    ))),
        ]),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label, value;
  final bool bold;
  final Color? color;
  const _SummaryRow(this.label, this.value, {this.bold = false, this.color});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                  fontSize: bold ? 15 : 13)),
          Text(value,
              style: TextStyle(
                  color: color ?? AppTheme.text1,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
                  fontSize: bold ? 16 : 13)),
        ]),
      );
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _Chip(
      {required this.label,
      required this.color,
      required this.selected,
      required this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: selected ? color : AppTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border:
                      Border.all(color: selected ? color : AppTheme.border)),
              child: Text(label,
                  style: TextStyle(
                      color: selected ? Colors.white : AppTheme.text2,
                      fontSize: 11,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500)),
            )),
      );
}

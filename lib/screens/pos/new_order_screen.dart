import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';
import 'menu_screen.dart';

class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({super.key});

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  final _api = ApiService.instance;

  List<Map<String, dynamic>> _tables = [];
  List<Map<String, dynamic>> _sections = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _api.getTables(),
        _api.getSections(),
      ]);
      _tables = List<Map<String, dynamic>>.from(asList(results[0]));
      _sections = List<Map<String, dynamic>>.from(asList(results[1]));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to load: $e'),
              backgroundColor: AppTheme.red),
        );
      }
    }
    setState(() => _loading = false);
  }

  void _onTableTap(Map<String, dynamic> table, String name) {
    final status = table['status'] as String? ?? 'available';
    final isOccupied = status == 'occupied';

    if (isOccupied) {
      // Show alert for occupied table
      showDialog(
        context: context,
        builder: (_) => Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    color: AppTheme.red.withOpacity(0.1),
                    shape: BoxShape.circle),
                child: Icon(Icons.table_restaurant,
                    color: AppTheme.red, size: 32),
              ),
               SizedBox(height: 14),
              Text('Table $name',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('This table is occupied. What would you like to do?',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
                  textAlign: TextAlign.center),
              SizedBox(height: 28),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                _TableActionBtn(
                  icon: Icons.close_rounded,
                  label: 'Cancel',
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                  onTap: () => Navigator.pop(context),
                ),
                _TableActionBtn(
                  icon: Icons.add_shopping_cart_rounded,
                  label: 'Add Items',
                  color: AppTheme.blue,
                  onTap: () {
                    Navigator.pop(context);
                    _goToMenu(
                        tableId: toIntOrNull(table['id']),
                        tableName: name,
                        orderType: 'dine_in');
                  },
                ),
                _TableActionBtn(
                  icon: Icons.receipt_long_rounded,
                  label: 'Bill',
                  color: AppTheme.accent,
                  onTap: () {
                    Navigator.pop(context);
                    _showBillDialog(table, name);
                  },
                ),
              ]),
            ]),
          ),
        ),
      );
    } else {
      _goToMenu(
        tableId: toIntOrNull(table['id']),
        tableName: name,
        orderType: 'dine_in',
      );
    }
  }

  Future<void> _showBillDialog(
      Map<String, dynamic> table, String tableName) async {
    final tableId = toIntOrNull(table['id']);
    if (tableId == null) return;

    // Show loading
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => Center(child: CircularProgressIndicator()));

    try {
      // Fetch active order for this table
      final res = await _api.getOrders(tableId: tableId);
      final orders = asList(res);
      // Get most recent in_progress or confirmed order
      final active = orders.firstWhere(
        (o) => ['confirmed', 'in_progress', 'ready'].contains(o['status']),
        orElse: () => orders.isNotEmpty ? orders.first : {},
      );

      if (!mounted) return;
      Navigator.pop(context); // close loading

      if (active.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('No active order found for Table $tableName'),
              backgroundColor: AppTheme.red),
        );
        return;
      }

      // Fetch full order detail
      final orderId = toIntOrNull(active['id']);
      Map<String, dynamic> fullOrder = active;
      if (orderId != null) {
        try {
          final detail = await _api.getOrder(orderId);
          fullOrder = asMap(detail).isNotEmpty ? asMap(detail) : active;
        } catch (_) {}
      }

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) =>
            _BillDialog(order: fullOrder, tableName: tableName, api: _api),
      ).then((_) => _load()); // refresh table status after billing
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // close loading
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Failed to load order: $e'),
            backgroundColor: AppTheme.red),
      );
    }
  }

  void _goToMenu({int? tableId, String? tableName, required String orderType}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MenuScreen(
          tableId: tableId,
          tableName: tableName ?? orderType,
          orderType: orderType,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final t in _tables) {
      final section = _sections.firstWhere(
        (s) => s['id'] == t['section_id'],
        orElse: () => {'name': 'Other'},
      );
      final key = section['name'] as String? ?? 'Other';
      grouped.putIfAbsent(key, () => []).add(t);
    }

    return Scaffold(
      
      appBar: AppBar(title: Text('New Order')),
      body: _loading
          ?  Center(child: CircularProgressIndicator())
          : Column(children: [
              // ── Takeaway / Delivery ──────────────────────────────────────
              Container(
                color: Theme.of(context).colorScheme.surface,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  Expanded(
                    child: _OrderTypeButton(
                      emoji: '🥡',
                      label: 'Takeaway',
                      color: AppTheme.primary,
                      onTap: () => _goToMenu(
                          tableName: '🥡 Takeaway', orderType: 'takeaway'),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: _OrderTypeButton(
                      emoji: '🛵',
                      label: 'Delivery',
                      color: AppTheme.accent,
                      onTap: () => _goToMenu(
                          tableName: '🛵 Delivery', orderType: 'delivery'),
                    ),
                  ),
                ]),
              ),
               Divider(height: 1),

              // ── Table grid ───────────────────────────────────────────────
              Expanded(
                child: _tables.isEmpty
                    ? const EmptyState(
                        message: 'No tables found',
                        icon: Icons.table_restaurant_outlined,
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: grouped.entries.map((entry) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: 10, top: 4),
                                  child: Text(
                                    entry.key.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                GridView.count(
                                  crossAxisCount: 4,
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 1.1,
                                  children: entry.value.map((t) {
                                    final status =
                                        t['status'] as String? ?? 'available';
                                    final isOccupied = status == 'occupied';
                                    final color = isOccupied
                                        ? AppTheme.red
                                        : AppTheme.accent;
                                    final name =
                                        t['table_number']?.toString() ??
                                            t['name']?.toString() ??
                                            '?';
                                    return GestureDetector(
                                      onTap: () => _onTableTap(t, name),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: color.withOpacity(0.07),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                              color: color.withOpacity(0.35),
                                              width: 1.5),
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              name,
                                              style: TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w900,
                                                color: color,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: color.withOpacity(0.12),
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: Text(
                                                status,
                                                style: TextStyle(
                                                  fontSize: 9,
                                                  color: color,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                                const SizedBox(height: 20),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
              ),
            ]),
    );
  }
}

class _OrderTypeButton extends StatelessWidget {
  final String emoji, label;
  final Color color;
  final VoidCallback onTap;

  const _OrderTypeButton({
    required this.emoji,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3), width: 1.5),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
                fontWeight: FontWeight.w700, color: color, fontSize: 13),
          ),
        ]),
      ),
    );
  }
}

// ── Bill Dialog ────────────────────────────────────────────────────────────
class _BillDialog extends StatefulWidget {
  final Map<String, dynamic> order;
  final String tableName;
  final ApiService api;

  const _BillDialog(
      {required this.order, required this.tableName, required this.api});

  @override
  State<_BillDialog> createState() => _BillDialogState();
}

class _BillDialogState extends State<_BillDialog> {
  final _fmt = NumberFormat('#,##0.00', 'en_IN');
  String _payMethod = 'cash';
  bool _paying = false;

  double get _total =>
      toDouble(widget.order['total_amount'] ?? widget.order['total'] ?? 0);
  double get _subtotal => toDouble(
      widget.order['subtotal'] ?? widget.order['subtotal_amount'] ?? 0);
  double get _tax {
    // API returns cgst_amount + sgst_amount + igst_amount separately
    final cgst = toDouble(widget.order['cgst_amount'] ?? 0);
    final sgst = toDouble(widget.order['sgst_amount'] ?? 0);
    final igst = toDouble(widget.order['igst_amount'] ?? 0);
    final combined = cgst + sgst + igst;
    if (combined > 0) return combined;
    // Fallback: tax_amount field
    final taxField =
        toDouble(widget.order['tax_amount'] ?? widget.order['tax'] ?? 0);
    if (taxField > 0) return taxField;
    // Last fallback: compute from total - subtotal
    final diff =
        _total - _subtotal - toDouble(widget.order['discount_amount'] ?? 0);
    return diff > 0 ? diff : 0;
  }

  double get _discount => toDouble(
      widget.order['discount_amount'] ?? widget.order['discount'] ?? 0);
  String get _invoiceNo =>
      widget.order['invoice_no']?.toString() ?? '#${widget.order['id']}';
  List<dynamic> get _items =>
      widget.order['items'] ?? widget.order['order_items'] ?? [];
  bool get _alreadyPaid => widget.order['payment_status'] == 'paid';

  Future<void> _collectPayment() async {
    setState(() => _paying = true);
    try {
      final orderId = toIntOrNull(widget.order['id']);
      if (orderId == null) throw Exception('Invalid order');

      await widget.api.addPayment(orderId, {
        'payments': [
          {
            'method': _payMethod,
            'amount': double.parse(_total.toStringAsFixed(2))
          }
        ],
      });
      await widget.api.updateOrderStatus(orderId, 'completed');

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Payment collected • $_invoiceNo'),
          backgroundColor: AppTheme.accent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e'), backgroundColor: AppTheme.red),
      );
    }
    if (mounted) setState(() => _paying = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // ── Header ──────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  colors: [Color(0xFFEA6500), Color(0xFF8B5CF6)]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(children: [
              Icon(Icons.receipt_long, color: Colors.white, size: 22),
               SizedBox(width: 10),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Bill — Table ${widget.tableName}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16)),
                    Text(_invoiceNo,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ])),
              if (_alreadyPaid)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: AppTheme.accent,
                      borderRadius: BorderRadius.circular(20)),
                  child: const Text('PAID',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800)),
                ),
              IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context)),
            ]),
          ),

          // ── Scrollable items + summary ───────────────────────────────
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Items
                    if (_items.isEmpty)
                      Center(
                          child: Text('No items',
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))))
                    else
                      ..._items.map((it) {
                        final item = it as Map;
                        final name = item['name']?.toString() ?? '';
                        final qty = toInt(item['quantity']);
                        final unitPrice =
                            toDouble(item['unit_price'] ?? item['price'] ?? 0);
                        final lineTotal = toDouble(item['line_total'] ??
                            item['subtotal'] ??
                            unitPrice * qty);
                        final addons = List.from(item['addons'] ?? []);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Qty badge
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Center(
                                      child: Text('$qty',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.primary))),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13)),
                                      if (addons.isNotEmpty)
                                        Text(
                                          addons
                                              .map((a) =>
                                                  (a as Map)['name'] ?? '')
                                              .join(', '),
                                          style: const TextStyle(
                                              color: AppTheme.accent,
                                              fontSize: 11),
                                        ),
                                      Text('₹${_fmt.format(unitPrice)} each',
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 11)),
                                    ])),
                                Text('₹${_fmt.format(lineTotal)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13)),
                              ]),
                        );
                      }),

                    const Divider(height: 24),

                    // Summary rows
                    _BillRow('Subtotal', '₹${_fmt.format(_subtotal)}'),
                    const SizedBox(height: 6),
                    Builder(builder: (_) {
                      final cgst = toDouble(widget.order['cgst_amount'] ?? 0);
                      final sgst = toDouble(widget.order['sgst_amount'] ?? 0);
                      final igst = toDouble(widget.order['igst_amount'] ?? 0);
                      if (cgst > 0 || sgst > 0) {
                        return Column(children: [
                          if (cgst > 0)
                            _BillRow('CGST', '₹${_fmt.format(cgst)}'),
                          if (sgst > 0) const SizedBox(height: 4),
                          if (sgst > 0)
                            _BillRow('SGST', '₹${_fmt.format(sgst)}'),
                          if (igst > 0) const SizedBox(height: 4),
                          if (igst > 0)
                            _BillRow('IGST', '₹${_fmt.format(igst)}'),
                        ]);
                      }
                      return _BillRow('Tax', '₹${_fmt.format(_tax)}');
                    }),
                    if (_discount > 0) ...[
                      SizedBox(height: 6),
                      _BillRow('Discount', '-₹${_fmt.format(_discount)}',
                          color: AppTheme.accent),
                    ],
                     Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1)),
                    _BillRow('Total', '₹${_fmt.format(_total)}',
                        bold: true, large: true),

                    // Payment method — only if not paid
                    if (!_alreadyPaid) ...[
                      const SizedBox(height: 20),
                      Text('Payment Method',
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))),
                      SizedBox(height: 10),
                      Row(children: [
                        _PayBtn(
                            label: '💵 Cash',
                            value: 'cash',
                            selected: _payMethod,
                            onTap: (v) => setState(() => _payMethod = v)),
                         SizedBox(width: 8),
                        _PayBtn(
                            label: '💳 Card',
                            value: 'card',
                            selected: _payMethod,
                            onTap: (v) => setState(() => _payMethod = v)),
                        const SizedBox(width: 8),
                        _PayBtn(
                            label: '📱 UPI',
                            value: 'upi',
                            selected: _payMethod,
                            onTap: (v) => setState(() => _payMethod = v)),
                      ]),
                    ],
                  ]),
            ),
          ),

          // ── Footer ──────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(20)),
            ),
            child: _alreadyPaid
                ? SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.check_circle,
                          color: AppTheme.accent),
                      label: const Text('Already Paid — Close',
                          style: TextStyle(
                              color: AppTheme.accent,
                              fontWeight: FontWeight.w700)),
                    ),
                  )
                : SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: _paying ? null : _collectPayment,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _paying
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2.5))
                          : Text(
                              'Collect ₹${_fmt.format(_total)} • ${_payMethod.toUpperCase()}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 15),
                            ),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  final String label, value;
  final bool bold, large;
  final Color? color;
  const _BillRow(this.label, this.value,
      {this.bold = false, this.large = false, this.color});
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                color: bold ? AppTheme.text1 : AppTheme.text3,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                fontSize: large ? 16 : 13,
              )),
          Text(value,
              style: TextStyle(
                color: color ?? (bold ? AppTheme.primary : AppTheme.text1),
                fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
                fontSize: large ? 20 : 13,
              )),
        ],
      );
}

class _PayBtn extends StatelessWidget {
  final String label, value, selected;
  final ValueChanged<String> onTap;
  const _PayBtn(
      {required this.label,
      required this.value,
      required this.selected,
      required this.onTap});
  @override
  Widget build(BuildContext context) {
    final sel = value == selected;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: sel ? AppTheme.primary.withOpacity(0.08) : AppTheme.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: sel ? AppTheme.primary : AppTheme.border,
                width: sel ? 2 : 1),
          ),
          child: Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  color: sel ? AppTheme.primary : AppTheme.text2)),
        ),
      ),
    );
  }
}

// ── Table action icon button ───────────────────────────────────────────────
class _TableActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _TableActionBtn({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            shape: BoxShape.circle,
            border: Border.all(color: color.withOpacity(0.25), width: 1.5),
          ),
          child: Icon(icon, color: color, size: 26),
        ),
        const SizedBox(height: 8),
        Text(label,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

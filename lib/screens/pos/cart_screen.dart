import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';
import '../../services/printer_service.dart';

// Holds a cart entry: qty + chosen addons
class CartEntry {
  int qty;
  int? variantId;
  String variantName;
  double variantPrice;
  List<Map<String, dynamic>> addons;

  CartEntry({
    required this.qty,
    this.variantId,
    this.variantName = '',
    this.variantPrice = 0,
    List<Map<String, dynamic>>? addons,
  }) : addons = addons ?? [];

  CartEntry copyWith({int? qty, List<Map<String, dynamic>>? addons}) =>
      CartEntry(
        qty: qty ?? this.qty,
        variantId: variantId,
        variantName: variantName,
        variantPrice: variantPrice,
        addons: addons ?? List.from(this.addons),
      );
}

class CartScreen extends StatefulWidget {
  final int? tableId;
  final String tableName;
  final String orderType;
  final Map<int, int> cart;
  final List<Map<String, dynamic>> menuItems;
  final Map<int, CartEntry>? cartEntries; // full entries with variant+addons

  const CartScreen({
    super.key,
    this.tableId,
    required this.tableName,
    required this.orderType,
    required this.cart,
    required this.menuItems,
    this.cartEntries,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _api = ApiService.instance;
  final _fmt = NumberFormat('#,##0.00', 'en_IN');
  final _notesCtrl = TextEditingController();

  // itemId -> CartEntry
  late Map<int, CartEntry> _entries;

  List<Map<String, dynamic>> _customers = [];
  int? _customerId;
  String _payMethod = 'cash';
  bool _loading = true;
  bool _placing = false;

  // Restaurant-level tax rate: cgst_pct + sgst_pct + igst_pct (as decimal e.g. 0.05)
  double _taxRate = 0.05; // default fallback
  double _cgst = 2.5, _sgst = 2.5, _igst = 0;

  @override
  void initState() {
    super.initState();
    _entries = widget.cartEntries != null
        ? Map<int, CartEntry>.from(widget.cartEntries!)
        : {for (final e in widget.cart.entries) e.key: CartEntry(qty: e.value)};
    _loadData();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      // 1. Get customers
      final custRes = await _api.getCustomers();
      _customers = List<Map<String, dynamic>>.from(asList(custRes));

      // 2. Get restaurant tax rates from /auth/me -> restaurant.{cgst_pct,sgst_pct,igst_pct}
      try {
        final me = await _api.me();
        final restaurant = me['data']?['restaurant'] ?? {};
        if (restaurant is Map) {
          _cgst = toDouble(restaurant['cgst_pct'] ?? 0);
          _sgst = toDouble(restaurant['sgst_pct'] ?? 0);
          _igst = toDouble(restaurant['igst_pct'] ?? 0);
          _taxRate = (_cgst + _sgst + _igst) / 100;
        }

        // if (cgst > 0 || sgst > 0 || igst > 0) {
        //   _cgst = cgst;
        //   _sgst = sgst;
        //   _igst = igst;
        //   _taxRate = (_cgst + _sgst + _igst) / 100;
        // } else {
        //   // Fallback: fetch restaurant settings directly
        //   final rid =
        //       toIntOrNull(restaurant['id'] ?? me['data']?['id'] ?? me['id']);
        //   if (rid != null) {
        //     final settings = await _api.getRestaurantSettings(rid);
        //     final s = settings['data'] ?? settings;
        //     if (s is Map) {
        //       _cgst = toDouble(s['cgst_pct'] ?? 2.5);
        //       _sgst = toDouble(s['sgst_pct'] ?? 2.5);
        //       _igst = toDouble(s['igst_pct'] ?? 0);
        //       _taxRate = (_cgst + _sgst + _igst) / 100;
        //     }
        //   }
        // }
      } catch (_) {
        // Keep defaults: 2.5+2.5 = 5%
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  Map<String, dynamic> _item(int id) =>
      widget.menuItems.firstWhere((i) => i['id'] == id, orElse: () => {});

  List<Map<String, dynamic>> _addonsFor(int id) {
    final item = _item(id);
    if (item.isEmpty) return [];
    final raw = item['addons'] ?? item['addon_groups'] ?? [];
    // Support both flat list and grouped: [{name, price}] or [{addons:[...]}]
    if (raw is! List) return [];
    final flat = <Map<String, dynamic>>[];
    for (final a in raw) {
      if (a is Map) {
        if (a.containsKey('addons') && a['addons'] is List) {
          // grouped format
          for (final sub in a['addons'] as List) {
            if (sub is Map) flat.add(Map<String, dynamic>.from(sub));
          }
        } else {
          flat.add(Map<String, dynamic>.from(a));
        }
      }
    }
    return flat;
  }

  void _setQty(int id, int qty) {
    setState(() {
      if (qty <= 0) {
        _entries.remove(id);
      } else {
        _entries[id] = (_entries[id] ?? CartEntry(qty: 0)).copyWith(qty: qty);
      }
    });
  }

  void _setAddons(int id, List<Map<String, dynamic>> addons) {
    setState(() {
      if (_entries.containsKey(id)) {
        _entries[id] = _entries[id]!.copyWith(addons: addons);
      }
    });
  }

  double _entryBase(int id) {
    final entry = _entries[id];
    final item = _item(id);
    if (entry == null || item.isEmpty) return 0;
    // Use variant price if set, else item base price
    final base = entry.variantPrice > 0
        ? entry.variantPrice
        : toDouble(item['base_price'] ?? item['price']);
    final addonTotal =
        entry.addons.fold<double>(0, (s, a) => s + toDouble(a['price']));
    return (base + addonTotal) * entry.qty;
  }

  // Uses restaurant-level tax rate (cgst+sgst+igst) from settings
  double _entryTax(int id) => _entryBase(id) * _taxRate;

  double _entryTotal(int id) => _entryBase(id) + _entryTax(id);

  double get _subtotal =>
      _entries.keys.fold(0.0, (s, id) => s + _entryBase(id));
  double get _tax => _entries.keys.fold(0.0, (s, id) => s + _entryTax(id));
  double get _total => _subtotal + _tax;
  int get _count => _entries.values.fold(0, (s, e) => s + e.qty);

  // ── Addon picker bottom sheet ────────────────────────────────────────────
  void _showAddonSheet(int itemId) {
    final available = _addonsFor(itemId);
    if (available.isEmpty) return;

    final item = _item(itemId);
    final current =
        List<Map<String, dynamic>>.from(_entries[itemId]?.addons ?? []);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _AddonSheet(
        itemName: item['name'] ?? '',
        available: available,
        selected: current,
        fmt: _fmt,
        onSave: (chosen) {
          _setAddons(itemId, chosen);
        },
      ),
    );
  }

  List<Map<String, dynamic>> _buildItems() {
    return _entries.entries.map((e) {
      final item = _item(e.key);
      final unitPrice = e.value.variantPrice > 0
          ? e.value.variantPrice
          : toDouble(item['base_price'] ?? item['price']);
      final taxRate = toDouble(
          item['tax_rate_pct'] ?? item['tax_rate'] ?? (_taxRate * 100));
      final addonExtra =
          e.value.addons.fold<double>(0, (s, a) => s + toDouble(a['price']));
      final lineTotal = (unitPrice + addonExtra) * e.value.qty;
      return {
        'menu_item_id': e.key,
        'name': item['name'],
        'quantity': e.value.qty,
        'unit_price': unitPrice,
        'price': unitPrice,
        'tax_rate_pct': taxRate,
        'line_total': double.parse(lineTotal.toStringAsFixed(2)),
        if (e.value.variantId != null) 'variant_id': e.value.variantId,
        if (e.value.addons.isNotEmpty)
          'addons': e.value.addons
              .map((a) => {
                    'addon_id': a['id'],
                    'name': a['name'],
                    'price': toDouble(a['price']),
                  })
              .toList(),
      };
    }).toList();
  }

  Map<String, dynamic> _buildPayload() => {
        'order_type': widget.orderType,
        'items': _buildItems(),
        'notes': _notesCtrl.text.trim(),
        'subtotal': double.parse(_subtotal.toStringAsFixed(2)),
        'tax_amount': double.parse(_tax.toStringAsFixed(2)),
        'cgst_amount':
            double.parse((_subtotal * _cgst / 100).toStringAsFixed(2)),
        'sgst_amount':
            double.parse((_subtotal * _sgst / 100).toStringAsFixed(2)),
        'igst_amount':
            double.parse((_subtotal * _igst / 100).toStringAsFixed(2)),
        'discount_amount': 0,
        'total_amount': double.parse(_total.toStringAsFixed(2)),
        if (widget.tableId != null) 'table_id': widget.tableId,
        if (_customerId != null) 'customer_id': _customerId,
      };

  // KOT only — sends order to kitchen, no payment
  Future<void> _sendKot() async {
    if (_entries.isEmpty) {
      _showError('Cart is empty');
      return;
    }
    setState(() => _placing = true);
    try {
      final res = await _api.createOrder(_buildPayload());
      final invoiceNo =
          res['data']?['invoice_no'] ?? res['invoice_no'] ?? 'KOT sent';
      // Auto-print KOT silently
      _printKotSilent(kotNo: invoiceNo);
      if (!mounted) return;
      _showDone(
        icon: Icons.kitchen,
        color: AppTheme.blue,
        title: 'KOT Sent!',
        subtitle: invoiceNo,
        message: 'Order sent to kitchen. Payment to be collected later.',
        actionLabel: 'Done',
      );
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('$e');
    }
    setState(() => _placing = false);
  }

  void _printKotSilent({required String kotNo}) {
    final items = _entries.entries.map((e) {
      final item = widget.menuItems.firstWhere(
          (m) => m['id'] == e.key, orElse: () => {});
      return <String, dynamic>{
        'name': item['name'] ?? '',
        'quantity': e.value.qty,
        'kot_item_addons': e.value.addons,
      };
    }).toList();
    PrinterService.instance.printKot(
      kotNo: kotNo,
      tableName: widget.tableName,
      items: items,
      time: DateTime.now(),
    ).catchError((_) => false);
  }

  // Place Order — sends to kitchen AND collects payment immediately
  Future<void> _placeOrder() async {
    if (_entries.isEmpty) {
      _showError('Cart is empty');
      return;
    }
    setState(() => _placing = true);
    try {
      final res = await _api.createOrder(_buildPayload());
      final data = res['data'] ?? res;
      final orderId = toIntOrNull(data['id']);
      final invoiceNo = data['invoice_no']?.toString() ?? '#$orderId';

      if (orderId != null) {
        await _api.addPayment(orderId, {
          'payments': [
            {
              'method': _payMethod,
              'amount': double.parse(_total.toStringAsFixed(2))
            }
          ],
        });
        await _api.updateOrderStatus(orderId, 'completed');
      }

      if (!mounted) return;
      _showDone(
        icon: Icons.check_circle,
        color: AppTheme.accent,
        title: 'Order Placed!',
        subtitle: invoiceNo,
        message:
            'Payment collected via ${_payMethod.toUpperCase()}. Order complete.',
        actionLabel: 'New Order',
      );
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('$e');
    }
    setState(() => _placing = false);
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppTheme.red),
    );
  }

  void _showDone({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String message,
    required String actionLabel,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 38),
          ),
          SizedBox(height: 16),
          Text(title,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
           SizedBox(height: 4),
          Text(subtitle,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: color.withOpacity(0.08),
                borderRadius: BorderRadius.circular(10)),
            child: Text(message,
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontSize: 12)),
          ),
          const SizedBox(height: 20),
          Row(children: [
            // Expanded(child: OutlinedButton(
            //   onPressed: () {
            //     Navigator.pop(context);
            //     Navigator.pop(context, true);
            //   },
            //   // child: const Text('Done'),
            // )),
            const SizedBox(width: 10),
            Expanded(
                child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(backgroundColor: color),
              child: Text(actionLabel),
            )),
          ]),
        ]),
      ),
    );
  }

  // keep old name for compatibility
  void _showSuccess(String invoiceNo) => _showDone(
        icon: Icons.check_circle,
        color: AppTheme.accent,
        title: 'Order Placed!',
        subtitle: invoiceNo,
        message: 'Payment collected. Order is complete.',
        actionLabel: 'New Order',
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Review Order',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(widget.tableName,
              style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))),
        ]),
        actions: [
          if (_count > 0)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '₹${_fmt.format(_total)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                      fontSize: 16),
                ),
              ),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // ── Cart items ───────────────────────────────────────────
                    _SectionLabel('Cart  ($_count items)'),
                    const SizedBox(height: 8),

                    if (_entries.isEmpty)
                      const _EmptyCart()
                    else
                      ..._entries.entries.map((entry) {
                        final item = _item(entry.key);
                        if (item.isEmpty) return const SizedBox.shrink();
                        final hasAddons = _addonsFor(entry.key).isNotEmpty;
                        final selectedAddons = entry.value.addons;
                        final vName = entry.value.variantName;
                        final displayName = vName.isNotEmpty
                            ? '${item['name'] ?? ''} ($vName)'
                            : item['name'] ?? '';
                        final unitPrice = entry.value.variantPrice > 0
                            ? entry.value.variantPrice
                            : toDouble(item['base_price'] ?? item['price']);
                        return _CartItemRow(
                          name: displayName,
                          price: '₹${_fmt.format(unitPrice)}',
                          lineTotal: '₹${_fmt.format(_entryBase(entry.key))}',
                          qty: entry.value.qty,
                          hasAddons: hasAddons,
                          selectedAddons: selectedAddons,
                          fmt: _fmt,
                          onRemove: () =>
                              _setQty(entry.key, entry.value.qty - 1),
                          onAdd: () => _setQty(entry.key, entry.value.qty + 1),
                          onEditAddons: hasAddons
                              ? () => _showAddonSheet(entry.key)
                              : null,
                        );
                      }),

                    SizedBox(height: 24),

                    // ── Customer ─────────────────────────────────────────────
                    _SectionLabel('Customer'),
                     SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: _customerId,
                          isExpanded: true,
                          items: [
                            const DropdownMenuItem<int>(
                              value: null,
                              child: Text('Walk-in Customer'),
                            ),
                            ..._customers.map((c) => DropdownMenuItem<int>(
                                  value: c['id'] as int,
                                  child: Text(c['name'] ?? ''),
                                )),
                          ],
                          onChanged: (v) => setState(() => _customerId = v),
                        ),
                      ),
                    ),

                    SizedBox(height: 16),

                    // ── Payment method ───────────────────────────────────────
                    _SectionLabel('Payment Method'),
                     SizedBox(height: 8),
                    Row(children: [
                      _PayChip(
                        label: '💵  Cash',
                        value: 'cash',
                        selected: _payMethod == 'cash',
                        onTap: () => setState(() => _payMethod = 'cash'),
                      ),
                      const SizedBox(width: 10),
                      _PayChip(
                        label: '💳  Card',
                        value: 'card',
                        selected: _payMethod == 'card',
                        onTap: () => setState(() => _payMethod = 'card'),
                      ),
                      const SizedBox(width: 10),
                      _PayChip(
                        label: '📱  UPI',
                        value: 'upi',
                        selected: _payMethod == 'upi',
                        onTap: () => setState(() => _payMethod = 'upi'),
                      ),
                    ]),

                    const SizedBox(height: 16),

                    // ── Notes ────────────────────────────────────────────────
                    _SectionLabel('Order Notes'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Any special instructions…',
                        hintStyle: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 13),
                        filled: true,
                        fillColor: AppTheme.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Theme.of(context).dividerColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Theme.of(context).dividerColor),
                        ),
                        contentPadding: const EdgeInsets.all(14),
                      ),
                    ),

                    SizedBox(height: 24),

                    // ── Summary ──────────────────────────────────────────────
                    _SectionLabel('Summary'),
                     SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Column(children: [
                        _TotalRow('Subtotal', '₹${_fmt.format(_subtotal)}'),
                        SizedBox(height: 8),
                        _TotalRow(
                          'GST (CGST ${_cgst.toStringAsFixed(1)}% + SGST ${_sgst.toStringAsFixed(1)}%${_igst > 0 ? ' + IGST ${_igst.toStringAsFixed(1)}%' : ''})',
                          '₹${_fmt.format(_tax)}',
                        ),
                         Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(height: 1),
                        ),
                        _TotalRow('Total', '₹${_fmt.format(_total)}',
                            bold: true),
                      ]),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),

              // ── KOT + Place Order buttons ─────────────────────────────────
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, -2))
                  ],
                ),
                child: _placing
                    ?  Center(
                        child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: CircularProgressIndicator()))
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        // Total display
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('Order Total',
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600)),
                                      Text('₹${_fmt.format(_total)}',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w900,
                                              fontSize: 22,
                                              color: Theme.of(context).colorScheme.onSurface)),
                                    ]),
                                Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                          'Subtotal ₹${_fmt.format(_subtotal)}',
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 11)),
                                      Text('Tax ₹${_fmt.format(_tax)}',
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                              fontSize: 11)),
                                    ]),
                              ]),
                        ),
                        // Two action buttons
                        Row(children: [
                          // KOT — send to kitchen only
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _entries.isEmpty ? null : _sendKot,
                              icon: Icon(Icons.kitchen, size: 18),
                              label:  Text('KOT',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14)),
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                side: BorderSide(
                                    color: _entries.isEmpty
                                        ? AppTheme.border
                                        : AppTheme.blue,
                                    width: 2),
                                foregroundColor: AppTheme.blue,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          // Place Order — KOT + payment
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: _entries.isEmpty ? null : _placeOrder,
                              icon: const Icon(Icons.payment,
                                  size: 18, color: Colors.white),
                              label: Text(
                                'Place Order  •  ${_payMethod.toUpperCase()}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: Colors.white),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.accent,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 4),
                        // Helper text
                        Text(
                          'KOT = Send to kitchen now, pay later   •   Place Order = Kitchen + payment done',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 10),
                        ),
                      ]),
              ),
            ]),
    );
  }
}

// ── Addon bottom sheet ────────────────────────────────────────────────────────

class _AddonSheet extends StatefulWidget {
  final String itemName;
  final List<Map<String, dynamic>> available;
  final List<Map<String, dynamic>> selected;
  final NumberFormat fmt;
  final ValueChanged<List<Map<String, dynamic>>> onSave;

  const _AddonSheet({
    required this.itemName,
    required this.available,
    required this.selected,
    required this.fmt,
    required this.onSave,
  });

  @override
  State<_AddonSheet> createState() => _AddonSheetState();
}

class _AddonSheetState extends State<_AddonSheet> {
  late List<Map<String, dynamic>> _selected;

  @override
  void initState() {
    super.initState();
    _selected = List.from(widget.selected);
  }

  bool _isSelected(Map<String, dynamic> addon) =>
      _selected.any((a) => a['id'] == addon['id']);

  void _toggle(Map<String, dynamic> addon) {
    setState(() {
      if (_isSelected(addon)) {
        _selected.removeWhere((a) => a['id'] == addon['id']);
      } else {
        _selected.add(addon);
      }
    });
  }

  double get _addonTotal =>
      _selected.fold(0, (s, a) => s + toDouble(a['price']));

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // Handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // Title
          Row(children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.itemName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    Text('Select add-ons',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                  ]),
            ),
            if (_addonTotal > 0)
              Text(
                '+₹${widget.fmt.format(_addonTotal)}',
                style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 14),
              ),
          ]),
          SizedBox(height: 16),

          // Addon list
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.45,
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.available.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: Theme.of(context).dividerColor),
              itemBuilder: (_, i) {
                final addon = widget.available[i];
                final selected = _isSelected(addon);
                final price = toDouble(addon['price']);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    addon['name'] ?? '',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: selected ? AppTheme.primary : AppTheme.text1,
                    ),
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (price > 0)
                      Text(
                        '+₹${widget.fmt.format(price)}',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                            fontSize: 12,
                            fontWeight: FontWeight.w500),
                      ),
                    const SizedBox(width: 8),
                    Checkbox(
                      value: selected,
                      activeColor: AppTheme.primary,
                      onChanged: (_) => _toggle(addon),
                    ),
                  ]),
                  onTap: () => _toggle(addon),
                );
              },
            ),
          ),

          const SizedBox(height: 16),

          // Confirm button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                widget.onSave(_selected);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                _selected.isEmpty
                    ? 'No Add-ons'
                    : 'Add  ${_selected.length} add-on${_selected.length == 1 ? '' : 's'}',
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

// ── Cart item row ─────────────────────────────────────────────────────────────

class _CartItemRow extends StatelessWidget {
  final String name, price, lineTotal;
  final int qty;
  final bool hasAddons;
  final List<Map<String, dynamic>> selectedAddons;
  final NumberFormat fmt;
  final VoidCallback onRemove, onAdd;
  final VoidCallback? onEditAddons;

  const _CartItemRow({
    required this.name,
    required this.price,
    required this.lineTotal,
    required this.qty,
    required this.hasAddons,
    required this.selectedAddons,
    required this.fmt,
    required this.onRemove,
    required this.onAdd,
    this.onEditAddons,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // Name + unit price
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
              SizedBox(height: 3),
              Text(price,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
            ]),
          ),
          const SizedBox(width: 10),

          // Qty stepper
          _QtyStepper(qty: qty, onRemove: onRemove, onAdd: onAdd),
          const SizedBox(width: 10),

          // Line total
          SizedBox(
            width: 76,
            child: Text(
              lineTotal,
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AppTheme.primary),
            ),
          ),
        ]),

        // Add-ons row
        if (hasAddons) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: onEditAddons,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: selectedAddons.isNotEmpty
                    ? AppTheme.primary.withOpacity(0.06)
                    : AppTheme.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selectedAddons.isNotEmpty
                      ? AppTheme.primary.withOpacity(0.3)
                      : AppTheme.border,
                ),
              ),
              child: Row(children: [
                Icon(
                  Icons.add_circle_outline,
                  size: 14,
                  color: selectedAddons.isNotEmpty
                      ? AppTheme.primary
                      : AppTheme.text3,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    selectedAddons.isEmpty
                        ? 'Add add-ons'
                        : selectedAddons.map((a) => a['name']).join(', '),
                    style: TextStyle(
                      fontSize: 11,
                      color: selectedAddons.isNotEmpty
                          ? AppTheme.primary
                          : AppTheme.text3,
                      fontWeight: selectedAddons.isNotEmpty
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (selectedAddons.isNotEmpty)
                  Text(
                    '+₹${fmt.format(selectedAddons.fold<double>(0, (s, a) => s + toDouble(a['price'])))}',
                    style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w700),
                  ),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right,
                    size: 14,
                    color: selectedAddons.isNotEmpty
                        ? AppTheme.primary
                        : AppTheme.text3),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

// ── Qty stepper ───────────────────────────────────────────────────────────────

class _QtyStepper extends StatelessWidget {
  final int qty;
  final VoidCallback onRemove, onAdd;

  const _QtyStepper(
      {required this.qty, required this.onRemove, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        _Btn(icon: Icons.remove, color: AppTheme.red, onTap: onRemove),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('$qty',
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ),
        _Btn(icon: Icons.add, color: AppTheme.accent, onTap: onAdd),
      ]),
    );
  }
}

class _Btn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _Btn({required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 15, color: color),
      ),
    );
  }
}

// ── Small helpers ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
          letterSpacing: 0.3,
        ),
      );
}

class _PayChip extends StatelessWidget {
  final String label, value;
  final bool selected;
  final VoidCallback onTap;

  const _PayChip({
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? AppTheme.primary.withOpacity(0.08)
                : AppTheme.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppTheme.primary : AppTheme.border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppTheme.primary : AppTheme.text2,
            ),
          ),
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  final String label, value;
  final bool bold;

  const _TotalRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: TextStyle(
              color: bold ? AppTheme.text1 : AppTheme.text3,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              fontSize: bold ? 15 : 13,
            )),
        Text(value,
            style: TextStyle(
              color: bold ? AppTheme.primary : AppTheme.text1,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
              fontSize: bold ? 17 : 13,
            )),
      ],
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 32),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.shopping_cart_outlined, size: 44, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)),
        SizedBox(height: 10),
        Text('Your cart is empty',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 14)),
      ]),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../utils/safe_convert.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';

// ── Purchase Orders List Screen ────────────────────────────────────────────
class PurchaseOrdersScreen extends StatefulWidget {
  const PurchaseOrdersScreen({super.key});
  @override
  State<PurchaseOrdersScreen> createState() => _PurchaseOrdersScreenState();
}

class _PurchaseOrdersScreenState extends State<PurchaseOrdersScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _pos = [];
  bool _loading = true;
  String? _filterStatus;

  final _statuses = ['pending', 'ordered', 'received', 'cancelled'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _pos = List<Map<String, dynamic>>.from(
          asList(await _api.getPurchaseOrders()));
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    if (_filterStatus == null) return _pos;
    return _pos.where((p) => p['status'] == _filterStatus).toList();
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));

  void _openNewPO() => Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => NewPurchaseOrderScreen(onSaved: _load)));

  void _openReceive(Map<String, dynamic> po) => showDialog(
        context: context,
        builder: (_) => _ReceivePODialog(po: po, onSaved: _load),
      );

  Color _statusColor(String s) {
    switch (s) {
      case 'received':
        return AppTheme.accent;
      case 'pending':
        return AppTheme.yellow;
      case 'ordered':
        return AppTheme.blue;
      case 'cancelled':
        return AppTheme.red;
      default:
        return AppTheme.text3;
    }
  }

  IconData _statusIcon(String s) {
    switch (s) {
      case 'received':
        return Icons.check_circle;
      case 'pending':
        return Icons.hourglass_empty;
      case 'ordered':
        return Icons.local_shipping;
      case 'cancelled':
        return Icons.cancel;
      default:
        return Icons.receipt_long;
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');
    final filtered = _filtered;

    // Summary stats
    final totalPOs = _pos.length;
    final pending = _pos.where((p) => p['status'] == 'pending').length;
    final received = _pos.where((p) => p['status'] == 'received').length;
    final totalValue =
        _pos.fold(0.0, (s, p) => s + toDouble(p['total_amount']));

    return Scaffold(
      
      appBar: AppBar(
        title: Text('Purchase Orders'),
        actions: [
          IconButton(icon:  Icon(Icons.refresh), onPressed: _load),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewPO,
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New PO',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: Column(children: [
        // ── Stats bar ────────────────────────────────────────────────────
        Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            _StatPill(
                label: 'Total', value: '$totalPOs', color: AppTheme.primary),
            SizedBox(width: 8),
            _StatPill(
                label: 'Pending', value: '$pending', color: AppTheme.yellow),
             SizedBox(width: 8),
            _StatPill(
                label: 'Received', value: '$received', color: AppTheme.accent),
            const Spacer(),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('Total Value',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                      fontSize: 10,
                      fontWeight: FontWeight.w600)),
              Text('₹${fmt.format(totalValue)}',
                  style: const TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 14)),
            ]),
          ]),
        ),

        // ── Status filter ─────────────────────────────────────────────
        Container(
          color: Theme.of(context).colorScheme.surface,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _FilterChip(
                  label: 'All',
                  selected: _filterStatus == null,
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                  onTap: () => setState(() => _filterStatus = null)),
              ..._statuses.map((s) => _FilterChip(
                    label: s.toUpperCase(),
                    selected: _filterStatus == s,
                    color: _statusColor(s),
                    onTap: () => setState(
                        () => _filterStatus = _filterStatus == s ? null : s),
                  )),
            ]),
          ),
        ),

        // ── List ─────────────────────────────────────────────────────
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? EmptyState(
                      message: _filterStatus != null
                          ? 'No $_filterStatus orders'
                          : 'No purchase orders yet.\nTap + New PO to create one.',
                      icon: Icons.receipt_long_outlined,
                      actionLabel: 'Create PO',
                      onAction: _openNewPO,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final po = filtered[i];
                        final status = po['status']?.toString() ?? 'pending';
                        final color = _statusColor(status);
                        final total = toDouble(po['total_amount']);
                        final poNo =
                            po['po_number']?.toString() ?? '#${po['id']}';
                        final vendor = po['vendor']?['name']?.toString() ??
                            po['vendor_name']?.toString() ??
                            '—';
                        final date =
                            po['order_date']?.toString().substring(0, 10) ??
                                '—';
                        final items = List.from(po['items'] ?? []);

                        return Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Theme.of(context).dividerColor),
                          ),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Header row
                                Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(children: [
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: BoxDecoration(
                                          color: color.withOpacity(0.1),
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      child: Icon(_statusIcon(status),
                                          color: color, size: 22),
                                    ),
                                    SizedBox(width: 12),
                                    Expanded(
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                          Text(poNo,
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 15,
                                                  color: Theme.of(context).colorScheme.onSurface)),
                                          Row(children: [
                                            Icon(Icons.store_outlined,
                                                size: 12,
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)),
                                            SizedBox(width: 4),
                                            Text(vendor,
                                                style: TextStyle(
                                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                    fontSize: 12)),
                                            SizedBox(width: 10),
                                             Icon(
                                                Icons.calendar_today_outlined,
                                                size: 12,
                                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)),
                                            SizedBox(width: 4),
                                            Text(date,
                                                style: TextStyle(
                                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                    fontSize: 12)),
                                          ]),
                                        ])),
                                    Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text('₹${fmt.format(total)}',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 16,
                                                  color: Theme.of(context).colorScheme.onSurface)),
                                          const SizedBox(height: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: color.withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                  color:
                                                      color.withOpacity(0.3)),
                                            ),
                                            child: Text(status.toUpperCase(),
                                                style: TextStyle(
                                                    color: color,
                                                    fontSize: 10,
                                                    fontWeight:
                                                        FontWeight.w800)),
                                          ),
                                        ]),
                                  ]),
                                ),

                                // Items summary
                                if (items.isNotEmpty) ...[
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 10),
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: items.take(4).map((it) {
                                        final name =
                                            (it as Map)['name']?.toString() ??
                                                '';
                                        final qty = it['quantity'] ?? 0;
                                        return Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                              color: Theme.of(context).scaffoldBackgroundColor,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                  color: Theme.of(context).dividerColor)),
                                          child: Text('$name × $qty',
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
                                        );
                                      }).toList()
                                        ..addAll(items.length > 4
                                            ? [
                                                Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                    decoration: BoxDecoration(
                                                        color:
                                                            AppTheme.background,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(6)),
                                                    child: Text(
                                                        '+${items.length - 4} more',
                                                        style: const TextStyle(
                                                            fontSize: 11,
                                                            color: AppTheme
                                                                .text3)))
                                              ]
                                            : []),
                                    ),
                                  ),
                                ],

                                // Action button for pending
                                if (status == 'pending' ||
                                    status == 'ordered') ...[
                                  const Divider(height: 1),
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                        14, 10, 14, 14),
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: () => _openReceive(po),
                                        icon: const Icon(Icons.inventory_2,
                                            size: 16),
                                        label: const Text('Mark as Received'),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.accent,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }
}

// ── New Purchase Order — Full Screen ──────────────────────────────────────
class NewPurchaseOrderScreen extends StatefulWidget {
  final VoidCallback onSaved;
  const NewPurchaseOrderScreen({super.key, required this.onSaved});
  @override
  State<NewPurchaseOrderScreen> createState() => _NewPurchaseOrderScreenState();
}

class _NewPurchaseOrderScreenState extends State<NewPurchaseOrderScreen> {
  final _api = ApiService.instance;
  List<Map<String, dynamic>> _vendors = [];
  List<Map<String, dynamic>> _inventory = [];
  int? _vendorId;
  final _date = TextEditingController(
      text: DateTime.now().toIso8601String().substring(0, 10));
  final _notes = TextEditingController();
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true, _saving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final res = await Future.wait([_api.getVendors(), _api.getInventory()]);
      setState(() {
        _vendors = List<Map<String, dynamic>>.from(asList(res[0]));
        _inventory = List<Map<String, dynamic>>.from(asList(res[1]));
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
  }

  void _addItem() {
    if (_inventory.isEmpty) return;
    setState(() => _items.add({
          'inventory_id': _inventory[0]['id'],
          'name': _inventory[0]['name'],
          'unit': _inventory[0]['unit'] ?? '',
          'quantity': 1,
          'unit_cost': toDouble(_inventory[0]['cost_per_unit']),
        }));
  }

  void _removeItem(int idx) => setState(() => _items.removeAt(idx));

  double get _subtotal => _items.fold(0.0,
      (s, item) => s + (toDouble(item['unit_cost']) * toInt(item['quantity'])));

  Future<void> _save() async {
    if (_vendorId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a vendor')));
      return;
    }
    if (_items.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Add at least one item')));
      return;
    }
    setState(() => _saving = true);
    try {
      await _api.createPurchaseOrder({
        'vendor_id': _vendorId,
        'order_date': _date.text,
        'notes': _notes.text.trim(),
        'items': _items,
      });
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  // Add new vendor inline popup
  void _addNewVendor() => showDialog(
        context: context,
        builder: (_) => _NewVendorDialog(onCreated: (vendor) async {
          await _loadData(); // refresh vendor list
          setState(() => _vendorId = toIntOrNull(vendor['id']));
        }),
      );

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0.00', 'en_IN');

    return Scaffold(
      
      appBar: AppBar(
        title: Text('New Purchase Order'),
        actions: [
          if (!_saving)
            TextButton(
              onPressed: _save,
              child:  Text('Create',
                  style: TextStyle(
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w800,
                      fontSize: 15)),
            ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Vendor ────────────────────────────────────────────
                    _SectionCard(
                      title: 'Vendor Details',
                      icon: Icons.store_outlined,
                      child: Column(children: [
                        Row(children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: _vendorId,
                              decoration: const InputDecoration(
                                  labelText: 'Select Vendor',
                                  prefixIcon: Icon(Icons.store, size: 18)),
                              items: _vendors
                                  .map((v) => DropdownMenuItem<int>(
                                        value: toIntOrNull(v['id']),
                                        child: Text(v['name'] ?? ''),
                                      ))
                                  .toList(),
                              onChanged: (v) => setState(() => _vendorId = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: _addNewVendor,
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('New',
                                style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 12)),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                            child: TextFormField(
                              controller: _date,
                              decoration: const InputDecoration(
                                  labelText: 'Order Date',
                                  prefixIcon:
                                      Icon(Icons.calendar_today, size: 18)),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _notes,
                          maxLines: 2,
                          decoration: const InputDecoration(
                              labelText: 'Notes (optional)',
                              prefixIcon: Icon(Icons.notes, size: 18)),
                        ),
                      ]),
                    ),

                    const SizedBox(height: 14),

                    // ── Items ─────────────────────────────────────────────
                    _SectionCard(
                      title: 'Items',
                      icon: Icons.inventory_2_outlined,
                      action: TextButton.icon(
                        onPressed: _addItem,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Item'),
                      ),
                      child: _items.isEmpty
                          ? Container(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                  child: Text(
                                      'No items added yet.\nTap Add Item to begin.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)))),
                            )
                          : Column(
                              children: _items.asMap().entries.map((e) {
                              final idx = e.key;
                              final item = e.value;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).scaffoldBackgroundColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Theme.of(context).dividerColor),
                                ),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(children: [
                                        Expanded(
                                          child: DropdownButtonFormField<int>(
                                            value: toIntOrNull(
                                                item['inventory_id']),
                                            decoration: const InputDecoration(
                                                labelText: 'Inventory Item',
                                                isDense: true),
                                            items: _inventory
                                                .map((inv) =>
                                                    DropdownMenuItem<int>(
                                                      value: toIntOrNull(
                                                          inv['id']),
                                                      child: Text(
                                                          inv['name'] ?? '',
                                                          style:
                                                              const TextStyle(
                                                                  fontSize:
                                                                      13)),
                                                    ))
                                                .toList(),
                                            onChanged: (v) {
                                              final inv = _inventory.firstWhere(
                                                  (i) =>
                                                      toIntOrNull(i['id']) == v,
                                                  orElse: () => {});
                                              if (inv.isNotEmpty)
                                                setState(() {
                                                  _items[idx]['inventory_id'] =
                                                      v;
                                                  _items[idx]['name'] =
                                                      inv['name'];
                                                  _items[idx]['unit'] =
                                                      inv['unit'] ?? '';
                                                  _items[idx]['unit_cost'] =
                                                      toDouble(
                                                          inv['cost_per_unit']);
                                                });
                                            },
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(Icons.delete_outline,
                                              color: AppTheme.red, size: 20),
                                          onPressed: () => _removeItem(idx),
                                        ),
                                      ]),
                                       SizedBox(height: 10),
                                      Row(children: [
                                        Expanded(
                                          child: TextFormField(
                                            initialValue: '${item['quantity']}',
                                            decoration: InputDecoration(
                                                labelText:
                                                    'Quantity (${item['unit'] ?? ''})',
                                                isDense: true),
                                            keyboardType: TextInputType.number,
                                            onChanged: (v) => setState(() =>
                                                _items[idx]['quantity'] =
                                                    int.tryParse(v) ?? 1),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: TextFormField(
                                            initialValue:
                                                '${item['unit_cost']}',
                                            decoration: const InputDecoration(
                                                labelText: 'Unit Cost (₹)',
                                                isDense: true),
                                            keyboardType: TextInputType.number,
                                            onChanged: (v) => setState(() =>
                                                _items[idx]['unit_cost'] =
                                                    double.tryParse(v) ?? 0),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Text('Total',
                                                  style: TextStyle(
                                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                                      fontSize: 10)),
                                              Text(
                                                '₹${fmt.format(toDouble(item['unit_cost']) * toInt(item['quantity']))}',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    color: AppTheme.primary,
                                                    fontSize: 13),
                                              ),
                                            ]),
                                      ]),
                                    ]),
                              );
                            }).toList()),
                    ),

                    SizedBox(height: 14),

                    // ── Summary ───────────────────────────────────────────
                    if (_items.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppTheme.primary.withOpacity(0.2)),
                        ),
                        child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                     Text('Order Total',
                                        style: TextStyle(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38),
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600)),
                                    Text('₹${fmt.format(_subtotal)}',
                                        style: const TextStyle(
                                            color: AppTheme.primary,
                                            fontSize: 24,
                                            fontWeight: FontWeight.w900)),
                                  ]),
                              Text(
                                  '${_items.length} item${_items.length == 1 ? '' : 's'}',
                                  style:
                                      TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38))),
                            ]),
                      ),

                    const SizedBox(height: 20),

                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Text('Create Purchase Order',
                                style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                    ),

                    const SizedBox(height: 40),
                  ]),
            ),
    );
  }
}

// ── Receive PO Dialog ─────────────────────────────────────────────────────
class _ReceivePODialog extends StatefulWidget {
  final Map<String, dynamic> po;
  final VoidCallback onSaved;
  const _ReceivePODialog({required this.po, required this.onSaved});
  @override
  State<_ReceivePODialog> createState() => _ReceivePODialogState();
}

class _ReceivePODialogState extends State<_ReceivePODialog> {
  final _api = ApiService.instance;
  late List<Map<String, dynamic>> _items;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _items = List<Map<String, dynamic>>.from(
      (widget.po['items'] ?? []).map((i) => {
            ...(i as Map<String, dynamic>),
            'received_qty': i['quantity'],
          }),
    );
  }

  Future<void> _confirm() async {
    setState(() => _saving = true);
    try {
      await _api.receivePurchaseOrder(
          toIntOrNull(widget.po['id']) ?? 0, _items);
      widget.onSaved();
      if (mounted) Navigator.pop(context);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Stock received successfully'),
              backgroundColor: AppTheme.accent),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(children: [
                  Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: AppTheme.accent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10)),
                      child: Icon(Icons.inventory_2,
                          color: AppTheme.accent, size: 20)),
                   SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Receive Stock',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Theme.of(context).colorScheme.onSurface)),
                        Text(
                            'PO: ${widget.po['po_number'] ?? '#${widget.po['id']}'}',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 12)),
                      ])),
                  IconButton(
                      icon: Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.pop(context)),
                ]),
                 SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 12),

                // Items
                if (_items.isEmpty)
                  Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                          child: Text('No items in this PO',
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38)))))
                else
                  ..._items.asMap().entries.map((e) {
                    final idx = e.key;
                    final item = e.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(item['name']?.toString() ?? '',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13)),
                              Text(
                                  'Ordered: ${item['quantity']} ${item['unit'] ?? ''}',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                            ])),
                        SizedBox(width: 12),
                        SizedBox(
                          width: 90,
                          child: TextFormField(
                            initialValue:
                                '${item['received_qty'] ?? item['quantity']}',
                            decoration: InputDecoration(
                              labelText: 'Received',
                              isDense: true,
                              suffix: Text(item['unit']?.toString() ?? '',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.38), fontSize: 11)),
                            ),
                            keyboardType: TextInputType.number,
                            onChanged: (v) => _items[idx]['received_qty'] =
                                int.tryParse(v) ?? item['quantity'],
                          ),
                        ),
                      ]),
                    );
                  }),

                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 14),

                // Actions
                Row(children: [
                  Expanded(
                      child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'))),
                  const SizedBox(width: 10),
                  Expanded(
                      child: ElevatedButton.icon(
                    onPressed: _saving ? null : _confirm,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.check_circle, size: 16),
                    label: const Text('Confirm Receipt'),
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accent),
                  )),
                ]),
              ]),
        ),
      ),
    );
  }
}

// ── New Vendor Popup Dialog ───────────────────────────────────────────────
class _NewVendorDialog extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>> onCreated;
  const _NewVendorDialog({required this.onCreated});
  @override
  State<_NewVendorDialog> createState() => _NewVendorDialogState();
}

class _NewVendorDialogState extends State<_NewVendorDialog> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _category = TextEditingController();
  final _gst = TextEditingController();
  bool _saving = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final res = await _api.createVendor({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'category': _category.text.trim(),
        'gst_number': _gst.text.trim(),
      });
      final vendor = res is Map
          ? (res['data'] ?? res) as Map<String, dynamic>
          : <String, dynamic>{};
      if (mounted) Navigator.pop(context);
      widget.onCreated(vendor);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Vendor "${_name.text}" added'),
              backgroundColor: AppTheme.accent),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20),
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(children: [
                      Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.store,
                              color: AppTheme.primary, size: 20)),
                      const SizedBox(width: 12),
                      const Expanded(
                          child: Text('New Vendor',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800))),
                      IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          onPressed: () => Navigator.pop(context)),
                    ]),
                    const SizedBox(height: 16),
                    const Divider(height: 1),
                    const SizedBox(height: 14),

                    // Fields
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(
                          labelText: 'Vendor Name *',
                          prefixIcon: Icon(Icons.store_outlined, size: 18)),
                      validator: (v) => v!.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _category,
                      decoration: const InputDecoration(
                          labelText: 'Category',
                          hintText: 'e.g. Vegetables, Dairy',
                          prefixIcon: Icon(Icons.category_outlined, size: 18)),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                          child: TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                            labelText: 'Phone',
                            prefixIcon: Icon(Icons.phone_outlined, size: 18)),
                      )),
                      const SizedBox(width: 10),
                      Expanded(
                          child: TextFormField(
                        controller: _gst,
                        decoration: const InputDecoration(
                            labelText: 'GST Number',
                            prefixIcon: Icon(Icons.receipt_outlined, size: 18)),
                      )),
                    ]),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined, size: 18)),
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('Cancel'))),
                      const SizedBox(width: 10),
                      Expanded(
                          child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Text('Add Vendor'),
                      )),
                    ]),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Small helper widgets ──────────────────────────────────────────────────
class _StatPill extends StatelessWidget {
  final String label, value;
  final Color color;
  const _StatPill(
      {required this.label, required this.value, required this.color});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.2))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(value,
              style: TextStyle(
                  color: color, fontWeight: FontWeight.w800, fontSize: 14)),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(color: color.withOpacity(0.7), fontSize: 11)),
        ]),
      );
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  const _FilterChip(
      {required this.label,
      required this.selected,
      required this.color,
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
              border: Border.all(color: selected ? color : AppTheme.border),
            ),
            child: Text(label,
                style: TextStyle(
                    color: selected ? Colors.white : AppTheme.text2,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
          ),
        ),
      );
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? action;
  const _SectionCard(
      {required this.title,
      required this.icon,
      required this.child,
      this.action});
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Theme.of(context).dividerColor)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 10),
            child: Row(children: [
              Icon(icon, color: AppTheme.primary, size: 18),
              SizedBox(width: 8),
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.onSurface)),
              const Spacer(),
              if (action != null) action!,
            ]),
          ),
          const Divider(height: 1),
          Padding(padding: const EdgeInsets.all(14), child: child),
        ]),
      );
}

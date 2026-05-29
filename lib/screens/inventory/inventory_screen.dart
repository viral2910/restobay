import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../../utils/safe_convert.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _api = ApiService.instance;
  final _fmt = NumberFormat('#,##0.00', 'en_IN');
  List<Map<String, dynamic>> _items = [], _filtered = [];
  bool _loading = true, _showLowOnly = false;
  final _search = TextEditingController();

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
      _items =
          List<Map<String, dynamic>>.from(asList(await _api.getInventory()));
      _filter();
    } catch (e) {
      _showErr('$e');
    }
    setState(() => _loading = false);
  }

  void _filter() {
    var list = _items.toList();
    if (_showLowOnly)
      list = list
          .where((i) =>
              (i['current_stock'] as num? ?? 0) <=
              (i['min_stock'] as num? ?? 0))
          .toList();
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty)
      list = list
          .where((i) => (i['name'] as String? ?? '').toLowerCase().contains(q))
          .toList();
    setState(() => _filtered = list);
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (await confirmDelete(context, item['name'])) {
      try {
        await (item['id']) ?? 0;
        await _load();
      } catch (e) {
        _showErr('$e');
      }
    }
  }

  void _showErr(String m) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(m), backgroundColor: AppTheme.red));
  void _openForm([Map<String, dynamic>? item]) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _InventoryForm(item: item, onSaved: _load));
  void _adjustStock(Map<String, dynamic> item) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StockAdjustSheet(item: item, onSaved: _load));

  @override
  Widget build(BuildContext context) {
    final lowCount = _items
        .where((i) =>
            (i['current_stock'] as num? ?? 0) <= (i['min_stock'] as num? ?? 0))
        .length;
    return Scaffold(
      
      appBar: AppBar(title: Text('Inventory'), actions: [
        IconButton(icon:  Icon(Icons.refresh), onPressed: _load)
      ]),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _openForm(),
          backgroundColor: AppTheme.primary,
          icon: const Icon(Icons.add, color: Colors.white),
          label: const Text('Add Item', style: TextStyle(color: Colors.white))),
      body: Column(children: [
        if (lowCount > 0)
          Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: AppTheme.yellow.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.yellow.withOpacity(0.3))),
              child: Row(children: [
                const Icon(Icons.warning_amber,
                    color: AppTheme.yellow, size: 22),
                const SizedBox(width: 10),
                Expanded(
                    child: Text('$lowCount items below minimum stock',
                        style: const TextStyle(
                            color: AppTheme.yellow,
                            fontWeight: FontWeight.w700))),
              ])),
        Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              AppSearchBar(
                  controller: _search,
                  hint: 'Search inventory…',
                  onClear: () {
                    _search.clear();
                    _filter();
                  }),
              const SizedBox(height: 8),
              Row(children: [
                GestureDetector(
                  onTap: () {
                    setState(() => _showLowOnly = !_showLowOnly);
                    _filter();
                  },
                  child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                          color: _showLowOnly ? AppTheme.red : AppTheme.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: _showLowOnly
                                  ? AppTheme.red
                                  : AppTheme.border)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.warning_amber,
                            size: 14,
                            color: _showLowOnly ? Colors.white : AppTheme.red),
                        const SizedBox(width: 4),
                        Text('Low Stock ($lowCount)',
                            style: TextStyle(
                                color:
                                    _showLowOnly ? Colors.white : AppTheme.red,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ])),
                ),
              ]),
            ])),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _filtered.isEmpty
                  ? EmptyState(
                      message: 'No inventory items',
                      icon: Icons.inventory_2_outlined,
                      actionLabel: 'Add Item',
                      onAction: () => _openForm())
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                      itemCount: _filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final item = _filtered[i];
                        final current =
                            (item['current_stock'] as num? ?? 0).toDouble();
                        final min = (item['min_stock'] as num? ?? 0).toDouble();
                        final isLow = current <= min;
                        final pct = min > 0
                            ? (current / (min * 2)).clamp(0.0, 1.0)
                            : 1.0;
                        return Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: isLow
                                      ? AppTheme.red.withOpacity(0.3)
                                      : AppTheme.border)),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                          color: isLow
                                              ? AppTheme.red.withOpacity(0.1)
                                              : AppTheme.accent
                                                  .withOpacity(0.1),
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                      child: Icon(Icons.inventory_2,
                                          color: isLow
                                              ? AppTheme.red
                                              : AppTheme.accent,
                                          size: 20)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(item['name'] ?? '',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: AppTheme.text1)),
                                        Text(
                                            '₹${_fmt.format(item['cost_per_unit'] ?? item['unit_cost'] ?? 0)} per ${item['unit'] ?? 'unit'}',
                                            style: const TextStyle(
                                                color: AppTheme.text3,
                                                fontSize: 12)),
                                      ])),
                                  Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                            '${_fmt.format(current)} ${item['unit'] ?? ''}',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w800,
                                                color: isLow
                                                    ? AppTheme.red
                                                    : AppTheme.text1)),
                                        Text('min: ${_fmt.format(min)}',
                                            style: const TextStyle(
                                                color: AppTheme.text3,
                                                fontSize: 11)),
                                      ]),
                                  PopupMenuButton<String>(
                                    onSelected: (v) {
                                      if (v == 'adjust') _adjustStock(item);
                                      if (v == 'edit') _openForm(item);
                                      if (v == 'delete') _delete(item);
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                          value: 'adjust',
                                          child: ListTile(
                                              leading: Icon(
                                                  Icons.add_circle_outline),
                                              title: Text('Adjust Stock'),
                                              dense: true)),
                                      PopupMenuItem(
                                          value: 'edit',
                                          child: ListTile(
                                              leading:
                                                  Icon(Icons.edit_outlined),
                                              title: Text('Edit'),
                                              dense: true)),
                                      PopupMenuItem(
                                          value: 'delete',
                                          child: ListTile(
                                              leading: Icon(
                                                  Icons.delete_outline,
                                                  color: AppTheme.red),
                                              title: Text('Delete',
                                                  style: TextStyle(
                                                      color: AppTheme.red)),
                                              dense: true)),
                                    ],
                                  ),
                                ]),
                                const SizedBox(height: 10),
                                ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                        value: pct,
                                        backgroundColor: AppTheme.border,
                                        color: isLow
                                            ? AppTheme.red
                                            : AppTheme.accent,
                                        minHeight: 6)),
                              ]),
                        );
                      }),
        ),
      ]),
    );
  }
}

class _StockAdjustSheet extends StatefulWidget {
  final Map<String, dynamic> item;
  final VoidCallback onSaved;
  const _StockAdjustSheet({required this.item, required this.onSaved});
  @override
  State<_StockAdjustSheet> createState() => _StockAdjustSheetState();
}

class _StockAdjustSheetState extends State<_StockAdjustSheet> {
  final _api = ApiService.instance;
  final _qty = TextEditingController();
  String _mode = 'add';
  bool _saving = false;

  Future<void> _save() async {
    final qty = double.tryParse(_qty.text);
    if (qty == null || qty <= 0) return;
    setState(() => _saving = true);
    try {
      // POST /api/inventory/{id}/adjust  ← RestoBayApi.php adjustStock
      await _api.adjustStock((toIntOrNull(widget.item['id']) ?? 0), _mode, qty);
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Adjust: ${widget.item['name']}',
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w800)),
                        IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.pop(context))
                      ]),
                  Text(
                      'Current: ${widget.item['current_stock']} ${widget.item['unit'] ?? ''}',
                      style: const TextStyle(color: AppTheme.text3)),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                        child: GestureDetector(
                            onTap: () => setState(() => _mode = 'add'),
                            child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                    color: _mode == 'add'
                                        ? AppTheme.accent.withOpacity(0.1)
                                        : AppTheme.surface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: _mode == 'add'
                                            ? AppTheme.accent
                                            : AppTheme.border,
                                        width: _mode == 'add' ? 2 : 1)),
                                child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.add,
                                          color: AppTheme.accent, size: 18),
                                      SizedBox(width: 4),
                                      Text('Add Stock',
                                          style: TextStyle(
                                              color: AppTheme.accent,
                                              fontWeight: FontWeight.w600))
                                    ])))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: GestureDetector(
                            onTap: () => setState(() => _mode = 'remove'),
                            child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                decoration: BoxDecoration(
                                    color: _mode == 'remove'
                                        ? AppTheme.red.withOpacity(0.1)
                                        : AppTheme.surface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: _mode == 'remove'
                                            ? AppTheme.red
                                            : AppTheme.border,
                                        width: _mode == 'remove' ? 2 : 1)),
                                child: const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.remove,
                                          color: AppTheme.red, size: 18),
                                      SizedBox(width: 4),
                                      Text('Remove',
                                          style: TextStyle(
                                              color: AppTheme.red,
                                              fontWeight: FontWeight.w600))
                                    ])))),
                  ]),
                  const SizedBox(height: 14),
                  TextField(
                      controller: _qty,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText:
                              'Quantity (${widget.item['unit'] ?? 'units'})',
                          hintText: '0.00')),
                  const SizedBox(height: 14),
                  SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                              backgroundColor: _mode == 'add'
                                  ? AppTheme.accent
                                  : AppTheme.red),
                          child: Text(
                              _mode == 'add' ? 'Add Stock' : 'Remove Stock'))),
                ])),
      );
}

class _InventoryForm extends StatefulWidget {
  final Map<String, dynamic>? item;
  final VoidCallback onSaved;
  const _InventoryForm({this.item, required this.onSaved});
  @override
  State<_InventoryForm> createState() => _InventoryFormState();
}

class _InventoryFormState extends State<_InventoryForm> {
  final _api = ApiService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _unit = TextEditingController(text: 'kg'),
      _stock = TextEditingController(text: '0'),
      _min = TextEditingController(text: '0'),
      _cost = TextEditingController(text: '0');
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final i = widget.item;
    if (i != null) {
      _name.text = i['name'] ?? '';
      _unit.text = i['unit'] ?? 'kg';
      _stock.text = '${i['current_stock'] ?? 0}';
      _min.text = '${i['min_stock'] ?? 0}';
      _cost.text = '${i['cost_per_unit'] ?? i['unit_cost'] ?? 0}';
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final data = {
      'name': _name.text.trim(),
      'unit': _unit.text.trim(),
      'current_stock': double.tryParse(_stock.text) ?? 0,
      'min_stock': double.tryParse(_min.text) ?? 0,
      'cost_per_unit': double.tryParse(_cost.text) ?? 0
    };
    try {
      if (widget.item != null)
        await _api.updateInventoryItem(widget.item!['id'] as int, data);
      else
        await _api.createInventoryItem(data);
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppTheme.red));
    }
    setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
                key: _form,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(widget.item == null ? 'Add Item' : 'Edit Item',
                                style: const TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.w800)),
                            IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.pop(context))
                          ]),
                      const SizedBox(height: 16),
                      FormFieldWrapper(
                          label: 'Item Name',
                          required: true,
                          child: TextFormField(
                              controller: _name,
                              validator: (v) => v!.isEmpty ? 'Required' : null,
                              decoration: const InputDecoration(
                                  hintText: 'e.g. Tomatoes'))),
                      Row(children: [
                        Expanded(
                            child: FormFieldWrapper(
                                label: 'Unit',
                                child: TextFormField(
                                    controller: _unit,
                                    decoration: const InputDecoration(
                                        hintText: 'kg / L / pcs')))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: FormFieldWrapper(
                                label: 'Cost/Unit ₹',
                                child: TextFormField(
                                    controller: _cost,
                                    keyboardType: TextInputType.number))),
                      ]),
                      Row(children: [
                        Expanded(
                            child: FormFieldWrapper(
                                label: 'Current Stock',
                                child: TextFormField(
                                    controller: _stock,
                                    keyboardType: TextInputType.number))),
                        const SizedBox(width: 12),
                        Expanded(
                            child: FormFieldWrapper(
                                label: 'Min Stock',
                                child: TextFormField(
                                    controller: _min,
                                    keyboardType: TextInputType.number))),
                      ]),
                      SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                              onPressed: _saving ? null : _save,
                              child: Text(widget.item == null
                                  ? 'Add Item'
                                  : 'Save Changes'))),
                    ]))),
      );
}

import 'dart:async';
import 'package:flutter/material.dart';

import '../../utils/theme.dart';
import '../../utils/safe_convert.dart';
import '../../services/api_service.dart';

class KotScreen extends StatefulWidget {
  const KotScreen({super.key});

  @override
  State<KotScreen> createState() => _KotScreenState();
}

class _KotScreenState extends State<KotScreen> {
  final _api = ApiService.instance;

  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  Timer? _timer;

  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _load();

    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await _api.getKots();
      final raw = asList(res);
      final list = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _all = list;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _pending =>
      _all.where((e) => e['status'] == 'pending').toList();
  List<Map<String, dynamic>> get _progress =>
      _all.where((e) => e['status'] == 'acknowledged').toList();
  List<Map<String, dynamic>> get _ready =>
      _all.where((e) => e['status'] == 'ready').toList();

  List<Map<String, dynamic>> get _current {
    if (_tab == 0) return _pending;
    if (_tab == 1) return _progress;
    return _ready;
  }

  Future<void> _update(int id, String status) async {
    await _api.updateKotStatus(id, status);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final total = _all.length;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        title: Text("KOT / KDS ($total)"),
      ),
      body: Column(
        children: [
          ColoredBox(
            color: theme.cardColor,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  _tabItem(
                      context, "Pending", 0, _pending.length, AppTheme.yellow),
                  _tabItem(
                      context, "Cooking", 1, _progress.length, AppTheme.blue),
                  _tabItem(context, "Ready", 2, _ready.length, AppTheme.accent),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _current.isEmpty
                    ? const Center(child: Text("No KOTs Found"))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _current.length,
                        itemBuilder: (_, i) => _card(context, _current[i]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _tabItem(
      BuildContext context, String title, int index, int count, Color color) {
    final theme = Theme.of(context);
    final active = _tab == index;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tab = index),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? color.withOpacity(0.15) : theme.cardColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? color : theme.dividerColor,
            ),
          ),
          child: Column(
            children: [
              Text(title,
                  style: TextStyle(fontWeight: FontWeight.bold, color: color)),
              Text("$count", style: TextStyle(color: color, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, Map k) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final order = k['order'] ?? {};
    final items = (order['items'] is List)
        ? List<Map<String, dynamic>>.from(order['items'])
        : <Map<String, dynamic>>[];

    final kotNo = k['kot_number'] ?? '#${k['id']}';
    final orderNo = order['invoice_no'] ?? '';
    final tableNo =
        order['table_number'] ?? order['table']?['table_number'] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(kotNo,
              style:
                  const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(orderNo.toString(),
              style: TextStyle(color: cs.onSurface.withOpacity(0.5))),
          const SizedBox(height: 4),
          Text("Table: $tableNo",
              style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),

          ...items.map((item) {
            final name = item['item_name'] ??
                item['name'] ??
                item['menu_item']?['name'] ??
                'Item';
            final qty = item['quantity'] ?? 1;
            final variant = item['variant_name'] ??
                item['variant']?['name'] ??
                item['menu_item']?['variant']?['name'];
            final addons = (item['addons'] is List)
                ? List<Map<String, dynamic>>.from(item['addons'])
                : (item['kot_item_addons'] is List)
                    ? List<Map<String, dynamic>>.from(item['kot_item_addons'])
                    : <Map<String, dynamic>>[];

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("$qty × $name",
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (variant != null && variant.toString().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 2),
                      child: Text("• $variant",
                          style: const TextStyle(
                              color: Colors.purple, fontSize: 12)),
                    ),
                  if (addons.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, top: 6),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: addons.map((a) {
                          final addonName = a['addon_name'] ?? a['name'] ?? '';
                          final addonQty = a['quantity'] ?? 1;
                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text("$addonName x$addonQty",
                                style: TextStyle(
                                    fontSize: 11, color: cs.onSurface)),
                          );
                        }).toList(),
                      ),
                    ),
                ],
              ),
            );
          }),

          // ── ACTION BUTTON (hidden on Ready tab) ──
          if (_tab != 2) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _tab == 0 ? AppTheme.yellow : AppTheme.blue,
                ),
                onPressed: () {
                  final id = toInt(k['id']);
                  if (_tab == 0) {
                    _update(id, 'acknowledged');
                  } else {
                    _update(id, 'ready');
                  }
                },
                child: Text(_tab == 0 ? "Start Cooking" : "Mark Ready"),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

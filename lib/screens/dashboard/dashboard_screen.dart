import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../utils/theme.dart';
import '../../widgets/shared_widgets.dart';
import '../../services/api_service.dart';
import '../pos/new_order_screen.dart';
import '../../utils/safe_convert.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _api = ApiService.instance;
  bool _loading = true;
  Map<String, dynamic> _stats = {};
  List<dynamic> _recentOrders = [];
  List<dynamic> _topItems = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.getDashboard();
      final data = asMap(res);
      _stats =
          Map<String, dynamic>.from(data['stats'] ?? data['summary'] ?? data);
      _recentOrders = data['recent_orders'] ?? data['orders'] ?? [];
      _topItems = data['top_items'] ?? data['top_selling'] ?? [];
    } catch (e) {
      _error = e.toString();
    }
    setState(() => _loading = false);
  }

  double _num(dynamic v) => toDouble(v);

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##0', 'en_IN');
    final fmtD = NumberFormat('#,##0.00', 'en_IN');
    final hour = DateTime.now().hour;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t1 = isDark ? AppTheme.text1Dark : AppTheme.text1;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
    final surface = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final divider = isDark ? AppTheme.borderDark : AppTheme.border;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$greeting 👋',
              style:
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text(DateFormat('EEEE, d MMM y').format(DateTime.now()),
              style: TextStyle(
                  color: t3, fontSize: 11, fontWeight: FontWeight.w400)),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const NewOrderScreen()))
                  .then((_) => _load()),
              icon: const Icon(Icons.add, size: 16, color: Colors.white),
              label: const Text('New Order',
                  style: TextStyle(color: Colors.white, fontSize: 12)),
              style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.cloud_off, size: 48, color: t3),
                  const SizedBox(height: 12),
                  Text(_error!,
                      style: TextStyle(color: t3), textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _load, child: const Text('Retry')),
                ]))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Stat cards
                          LayoutBuilder(builder: (_, bc) {
                            final cardW = (bc.maxWidth - 12) / 2;
                            return Wrap(spacing: 12, runSpacing: 12, children: [
                              _StatCard(
                                  width: cardW,
                                  label: 'Total Revenue',
                                  value:
                                      '₹${fmt.format(_num(_stats['total_revenue'] ?? _stats['revenue'] ?? 0))}',
                                  sub: 'All time',
                                  icon: Icons.currency_rupee,
                                  color: AppTheme.primary),
                              _StatCard(
                                  width: cardW,
                                  label: 'Total Orders',
                                  value:
                                      '${_stats['total_orders'] ?? _stats['orders_count'] ?? 0}',
                                  sub:
                                      '${_stats['completed_orders'] ?? 0} completed',
                                  icon: Icons.receipt_long,
                                  color: AppTheme.blue),
                              _StatCard(
                                  width: cardW,
                                  label: 'Active Tables',
                                  value:
                                      '${_stats['occupied_tables'] ?? 0}/${_stats['total_tables'] ?? 0}',
                                  sub: 'occupied now',
                                  icon: Icons.table_restaurant,
                                  color: AppTheme.purple),
                              _StatCard(
                                  width: cardW,
                                  label: 'Low Stock',
                                  value: '${_stats['low_stock_count'] ?? 0}',
                                  sub: 'items below min',
                                  icon: Icons.warning_amber,
                                  color: (_num(_stats['low_stock_count']) > 0)
                                      ? AppTheme.red
                                      : AppTheme.accent),
                            ]);
                          }),
                          const SizedBox(height: 24),

                          // Top Items
                          if (_topItems.isNotEmpty) ...[
                            Text('Top Selling Items',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: t1)),
                            const SizedBox(height: 12),
                            ..._topItems
                                .take(5)
                                .toList()
                                .asMap()
                                .entries
                                .map((e) {
                              final item = e.value as Map;
                              final medals = ['🥇', '🥈', '🥉', '4️⃣', '5️⃣'];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: divider)),
                                child: Row(children: [
                                  Text(medals[e.key],
                                      style: const TextStyle(fontSize: 18)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Text(
                                          item['name']?.toString() ?? '',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600),
                                          overflow: TextOverflow.ellipsis)),
                                  Text(
                                      '${item['qty'] ?? item['total_quantity'] ?? 0} sold',
                                      style:
                                          TextStyle(color: t3, fontSize: 12)),
                                  const SizedBox(width: 12),
                                  Text(
                                      '₹${fmt.format(_num(item['revenue'] ?? item['total_revenue'] ?? 0))}',
                                      style: const TextStyle(
                                          color: AppTheme.accent,
                                          fontWeight: FontWeight.w700)),
                                ]),
                              );
                            }),
                            const SizedBox(height: 24),
                          ],

                          // Recent Orders
                          if (_recentOrders.isNotEmpty) ...[
                            Text('Recent Orders',
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: t1)),
                            const SizedBox(height: 12),
                            ..._recentOrders.take(8).map((o) {
                              final order = o as Map;
                              final invoiceNo =
                                  order['invoice_no']?.toString() ??
                                      '#${order['id']}';
                              final tableNo =
                                  order['table']?['table_number']?.toString() ??
                                      'Takeaway';
                              final total = _num(
                                  order['total_amount'] ?? order['total'] ?? 0);
                              final status =
                                  order['status']?.toString() ?? 'draft';
                              final type =
                                  (order['order_type']?.toString() ?? '')
                                      .replaceAll('_', ' ');
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                    color: surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: divider)),
                                child: Row(children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                        color:
                                            AppTheme.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8)),
                                    child: const Icon(Icons.receipt_long,
                                        color: AppTheme.primary, size: 18),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                        Text(invoiceNo,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700),
                                            overflow: TextOverflow.ellipsis),
                                        Text('$type · $tableNo',
                                            style: TextStyle(
                                                color: t3, fontSize: 12),
                                            overflow: TextOverflow.ellipsis),
                                      ])),
                                  Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text('₹${fmtD.format(total)}',
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13)),
                                        const SizedBox(height: 4),
                                        StatusBadge(status),
                                      ]),
                                ]),
                              );
                            }),
                          ],

                          if (_recentOrders.isEmpty &&
                              _topItems.isEmpty &&
                              _stats.isEmpty)
                            const EmptyState(
                                message: 'No data yet. Place your first order!',
                                icon: Icons.dashboard_outlined),
                          const SizedBox(height: 40),
                        ]),
                  ),
                ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final double width;
  final String label, value;
  final String? sub;
  final IconData icon;
  final Color color;

  const _StatCard(
      {required this.width,
      required this.label,
      required this.value,
      this.sub,
      required this.icon,
      required this.color});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final t1 = isDark ? AppTheme.text1Dark : AppTheme.text1;
    final t3 = isDark ? AppTheme.text3Dark : AppTheme.text3;
    final surface = isDark ? AppTheme.surfaceDark : AppTheme.surface;
    final divider = isDark ? AppTheme.borderDark : AppTheme.border;

    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: divider),
        ),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(
                    child: Text(label,
                        style: TextStyle(
                            color: t3,
                            fontSize: 11,
                            fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis)),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8)),
                  child: Icon(icon, color: color, size: 16),
                ),
              ]),
              const SizedBox(height: 8),
              Text(value,
                  style: TextStyle(
                      color: t1, fontSize: 20, fontWeight: FontWeight.w900),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1),
              if (sub != null)
                Text(sub!,
                    style: TextStyle(color: t3, fontSize: 10),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1),
            ]),
      ),
    );
  }
}
